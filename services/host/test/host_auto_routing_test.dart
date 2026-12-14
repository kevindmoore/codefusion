import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/host_service.dart';
import 'package:codefusion_host/src/routing/claude_cli_classifier.dart';
import 'package:codefusion_host/src/routing/host_routing_handler.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

import 'fake_router_starter.dart';

/// Records each turn request and the order of events around it.
class _RecordingAdapter implements AiProviderAdapter {
  _RecordingAdapter(this.log, [this.kind = ProviderKind.claudeCode]);

  final List<String> log;
  final ProviderKind kind;
  final requests = StreamController<ProviderTurnRequest>.broadcast();

  @override
  ProviderCapabilities get capabilities =>
      ProviderCapabilities(kind: kind, displayName: 'Recording');

  @override
  Future<bool> isAvailable() async => true;

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) {
    log.add(
      '${kind == ProviderKind.claudeCode ? '' : '${kind.name}:'}'
      'provider:${request.model}/${request.effort}',
    );
    requests.add(request);
    return Stream.value(
      AgentEvent(
        conversationId: request.conversationId,
        kind: AgentEventKind.completed,
      ),
    );
  }

  @override
  Future<void> cancel(String conversationId) async {}
}

/// A minimal OpenAI-compatible server. The first chat call with a
/// `response_format` is rejected to exercise the retry-without-schema path.
Future<HttpServer> _fakeRouterServer(String answer) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  var rejectedSchema = false;
  server.listen((req) async {
    final body = await utf8.decoder.bind(req).join();
    req.response.headers.contentType = ContentType.json;
    if (req.uri.path.endsWith('/models')) {
      req.response.write(
        jsonEncode({
          'data': [
            {'id': 'tiny-router'},
            {'id': 'big-router'},
          ],
        }),
      );
    } else if (!rejectedSchema && body.contains('response_format')) {
      rejectedSchema = true;
      req.response.statusCode = 400;
      req.response.write('{"error":"response_format not supported"}');
    } else {
      req.response.write(
        jsonEncode({
          'choices': [
            {
              'message': {'content': answer},
              'finish_reason': 'stop',
            },
          ],
        }),
      );
    }
    await req.response.close();
  });
  return server;
}

void main() {
  late HttpServer routerServer;
  late CodeFusionDatabase db;
  late CodeFusionHostService host;
  late HostClient client;
  late _RecordingAdapter adapter;
  late _RecordingAdapter codex;
  final log = <String>[];
  late FakeRouterStarter claudeCli;

  setUp(() async {
    log.clear();
    claudeCli = FakeRouterStarter(
      () => FakeRouterProcess(
        stdout: cliResult({
          'kind': 'build',
          'tier': 2,
          'confidence': 0.9,
          'reason': 'r',
        }),
      ),
    );
    routerServer = await _fakeRouterServer(
      '{"kind":"build","tier":3,"confidence":0.9,"reason":"several layers"}',
    );
    db = CodeFusionDatabase(NativeDatabase.memory());
    adapter = _RecordingAdapter(log);
    codex = _RecordingAdapter(log, ProviderKind.codex);
    host = CodeFusionHostService(
      db: db,
      providerRegistry: ProviderRegistry()
        ..register(adapter)
        ..register(codex),
      routing: HostRoutingHandler(
        configStore: RouterConfigStore(null),
        // Never the real `claude`: a fake CLI that answers build/2.
        claudeClassifier: ClaudeCliClassifier(
          executablePath: 'claude',
          startProcess: claudeCli.call,
        ),
      ),
    );
    await host.start();
    client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
    await client.connect();
    client.events.listen((e) {
      if (e.method == HostMethods.eventAgentDelta &&
          e.payload['role'] == 'routing') {
        log.add('routing:${e.payload['text']}');
      }
    });
  });

  tearDown(() async {
    await client.dispose();
    await host.stop();
    await db.close();
    await routerServer.close(force: true);
  });

  RouterEndpointConfig config() => RouterEndpointConfig(
    backend: RouterBackend.local,
    baseUrl: 'http://127.0.0.1:${routerServer.port}/v1',
    model: 'tiny-router',
  );

  Future<ProviderTurnRequest> send(String convId, {String? model}) {
    final next = adapter.requests.stream.first;
    unawaited(
      client.sendMessage(
        convId,
        'add offline support',
        executeProvider: true,
        provider: ProviderKind.claudeCode,
        workingDirectory: Directory.systemTemp.path,
        model: model,
        effort: 'low',
      ),
    );
    return next.timeout(const Duration(seconds: 5));
  }

  test('Auto announces the chosen model before the provider runs', () async {
    await client.saveRouterConfig(config());
    final project = await client.addProject('/tmp/cf-auto-a');
    final conv = (await client.listConversations(project.id)).first;

    final req = await send(conv.id, model: RoutingDecision.autoModelId);
    expect((req.model, req.effort), ('opus', 'high'));
    expect(log, hasLength(2));
    expect(
      log.first,
      'routing:Auto → Claude Opus · high (build, tier 3): several layers',
    );
    expect(log.last, 'provider:opus/high');

    final messages = await client.listConversationMessages(conv.id);
    final routing = messages.where((m) => m.role == 'routing').toList();
    expect(routing.single.text, startsWith('Auto → Claude Opus · high'));
  });

  test('Auto leaves a slash command on the conversation provider', () async {
    await client.saveRouterConfig(config());
    final project = await client.addProject('/tmp/cf-auto-slash');
    final conv = (await client.listConversations(project.id)).first;

    final next = adapter.requests.stream.first;
    unawaited(
      client.sendMessage(
        conv.id,
        '/compact keep the test plan',
        executeProvider: true,
        provider: ProviderKind.claudeCode,
        workingDirectory: Directory.systemTemp.path,
        model: RoutingDecision.autoModelId,
      ),
    );
    final req = await next.timeout(const Duration(seconds: 5));
    expect(req.prompt, '/compact keep the test plan');
    expect((req.model, req.effort), (null, null));
    expect(log, ['provider:null/null'], reason: 'no routing decision');
  });

  test('Auto can move a turn to another provider with a handoff', () async {
    await client.saveRouterConfig(
      config().copyWith(
        routingTable: {
          'build': [
            'sonnet:medium',
            'sonnet:medium',
            'codex/gpt-6.2-sol:high',
            'opus:xhigh',
          ],
        },
      ),
    );
    final project = await client.addProject('/tmp/cf-auto-x');
    final conv = (await client.listConversations(project.id)).first;
    final updated = client.events
        .where((e) => e.method == HostMethods.eventConversationUpdated)
        .map(
          (e) => Conversation.fromJson(
            (e.payload['conversation'] as Map).cast<String, Object?>(),
          ),
        )
        .firstWhere((c) => c.id == conv.id && c.provider == ProviderKind.codex);

    final next = codex.requests.stream.first;
    unawaited(
      client.sendMessage(
        conv.id,
        'add offline support',
        executeProvider: true,
        provider: ProviderKind.claudeCode,
        workingDirectory: Directory.systemTemp.path,
        model: RoutingDecision.autoModelId,
        nativeSessionId: 'claude-session-1',
      ),
    );
    final req = await next.timeout(const Duration(seconds: 5));

    expect((req.model, req.effort), ('gpt-6.2-sol', 'high'));
    expect(req.nativeSessionId, isNull, reason: 'Codex cannot resume Claude');
    expect(
      req.systemPromptAppend,
      contains('switched from claudeCode to codex'),
    );
    expect(log, [
      'routing:Auto → Codex gpt-6.2-sol · high (build, tier 3): several layers',
      'codex:provider:gpt-6.2-sol/high',
    ]);
    final moved = await updated.timeout(const Duration(seconds: 5));
    expect(moved.model, RoutingDecision.autoModelId);
    expect(moved.nativeSessionId, isNull);
  });

  test('Auto without a router set up falls back and says so', () async {
    await client.saveRouterConfig(
      const RouterEndpointConfig(backend: RouterBackend.local),
    );
    final project = await client.addProject('/tmp/cf-auto-b');
    final conv = (await client.listConversations(project.id)).first;
    final req = await send(conv.id, model: RoutingDecision.autoModelId);
    expect((req.model, req.effort), ('sonnet', 'medium'));
    expect(log.first, startsWith('routing:Auto (fallback) → Claude Sonnet'));
    expect(log.first, contains('router not set up'));
  });

  test('a manual model runs as chosen with no routing line', () async {
    await client.saveRouterConfig(config());
    final project = await client.addProject('/tmp/cf-auto-c');
    final conv = (await client.listConversations(project.id)).first;
    final req = await send(conv.id, model: 'haiku');
    expect((req.model, req.effort), ('haiku', 'low'));
    expect(log, ['provider:haiku/low']);
  });

  test('router settings: list models and test connection', () async {
    final models = await client.listRouterModels(config());
    expect(models.models, ['tiny-router', 'big-router']);
    final result = await client.testRouter(config());
    expect(result.ok, isTrue);
    expect((result.kind, result.tier), ('build', 3));

    final unreachable = await client.testRouter(
      const RouterEndpointConfig(
        backend: RouterBackend.local,
        baseUrl: 'http://127.0.0.1:9/v1',
        model: 'x',
      ),
    );
    expect(unreachable.ok, isFalse);
    expect(unreachable.error, isNotEmpty);
  });

  test('Auto routes with Claude Haiku by default', () async {
    final project = await client.addProject('/tmp/cf-auto-h');
    final conv = (await client.listConversations(project.id)).first;
    final req = await send(conv.id, model: RoutingDecision.autoModelId);
    expect((req.model, req.effort), ('sonnet', 'medium'));
    expect(
      log.first,
      'routing:Auto → Claude Sonnet · medium (build, tier 2): r',
    );
    final args = claudeCli.spawns.single.args;
    expect(args[args.indexOf('--model') + 1], 'haiku');
  });

  test('router.status offers Auto when its router can run', () async {
    final claude = await client.getRouterStatus();
    expect(claude.autoAvailable, isTrue);
    expect((claude.backend, claude.routerModel), ('claude', 'haiku'));

    await client.saveRouterConfig(
      const RouterEndpointConfig(backend: RouterBackend.local),
    );
    final local = await client.getRouterStatus();
    expect(local.autoAvailable, isFalse);
    expect(local.reason, contains('local router'));
  });
}
