import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/git_engine.dart';
import 'package:codefusion_host/src/host_agent_handler.dart';
import 'package:codefusion_host/src/host_conversation_handler.dart';
import 'package:codefusion_host/src/host_intelligence_handler.dart';
import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/host_turn_routes.dart';
import 'package:codefusion_host/src/permissions/host_permission_handler.dart';
import 'package:codefusion_host/src/permissions/permission_store.dart';
import 'package:codefusion_host/src/provider_availability.dart';
import 'package:codefusion_host/src/routing/host_routing_handler.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:codefusion_host/src/routing/turn_router.dart';
import 'package:codefusion_host/src/turn_files_store.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:intelligence/intelligence.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

/// A provider whose turns emit [script] and then wait for [hold] (if set)
/// before completing. Stop ends the turn with `cancelled`.
class _FakeAdapter implements AiProviderAdapter {
  _FakeAdapter(this.kind, {this.available = true});

  final ProviderKind kind;
  final bool available;
  final requests = <ProviderTurnRequest>[];
  final cancels = <String>[];
  List<AgentEvent> Function(String convId) script = (_) => const [];
  Completer<void>? hold;
  final _open = <String, StreamController<AgentEvent>>{};

  @override
  ProviderCapabilities get capabilities =>
      ProviderCapabilities(kind: kind, displayName: kind.name);

  @override
  Future<bool> isAvailable() async => available;

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) {
    requests.add(request);
    final id = request.conversationId;
    final c = _open[id] = StreamController<AgentEvent>();
    () async {
      await null;
      c.add(
        AgentEvent(
          conversationId: id,
          kind: AgentEventKind.sessionBound,
          nativeSessionId: '${kind.name}-session',
        ),
      );
      script(id).forEach(c.add);
      await hold?.future;
      if (c.isClosed) return;
      c.add(AgentEvent(conversationId: id, kind: AgentEventKind.completed));
      await c.close();
    }();
    return c.stream;
  }

  @override
  Future<void> cancel(String conversationId) async {
    cancels.add(conversationId);
    final c = _open.remove(conversationId);
    if (c == null || c.isClosed) return;
    c.add(
      AgentEvent(
        conversationId: conversationId,
        kind: AgentEventKind.cancelled,
      ),
    );
    await c.close();
  }
}

Future<void> _until(bool Function() condition) async {
  for (var i = 0; i < 400 && !condition(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(condition(), isTrue, reason: 'timed out waiting');
}

void main() {
  late CodeFusionDatabase db;
  late Directory dir;
  late _FakeAdapter claude;
  late _FakeAdapter codex;
  late List<(String, Map<String, Object?>)> events;
  late ProviderRegistry registry;
  final permissions = HostPermissionHandler(store: PermissionStore(null));

  setUp(() async {
    db = CodeFusionDatabase(NativeDatabase.memory());
    dir = Directory.systemTemp.createTempSync('cf-turns-');
    claude = _FakeAdapter(ProviderKind.claudeCode);
    codex = _FakeAdapter(ProviderKind.codex);
    registry = ProviderRegistry()
      ..register(claude)
      ..register(codex);
    events = [];
    final now = DateTime.now().toUtc();
    await db.upsertProject(
      Project(
        id: 'p',
        name: 'p',
        rootPath: dir.path,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.upsertConversation(
      Conversation(
        id: 'c',
        projectId: 'p',
        title: 'c',
        nativeSessionId: 'claude-old-session',
        model: RoutingDecision.autoModelId,
        createdAt: now,
        updatedAt: now,
      ),
    );
  });
  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  void emit(String m, Map<String, Object?> p) => events.add((m, p));
  Iterable<Map<String, Object?>> doneEvents() => [
    for (final (m, p) in events)
      if (m == HostMethods.eventAgentDelta && p['done'] == true) p,
  ];
  Future<ConversationStatus> status() async =>
      (await db.getConversation('c'))!.status;

  /// A router whose table sends `build` turns to Codex. [gate], when set,
  /// holds the router call (the slow part of Auto setup).
  TurnRouter codexRouter({Completer<void>? gate, Completer<void>? called}) {
    final store = RouterConfigStore(null);
    store.save(
      const RouterEndpointConfig(
        baseUrl: 'http://127.0.0.1:1/v1',
        model: 'router',
        routingTable: {
          'build': [
            'codex/gpt-5:medium', 'codex/gpt-5:medium', //
            'codex/gpt-5:medium', 'codex/gpt-5:medium',
          ],
        },
      ),
    );
    return TurnRouter(
      configStore: store,
      countTrackedFiles: (_) async => 1,
      classify: (c, {required prompt, trackedFiles, earlierRequest}) async {
        if (called != null && !called.isCompleted) called.complete();
        await gate?.future;
        return (kind: 'build', tier: 2, confidence: 0.9, reason: 'r');
      },
    );
  }

  HostTurnRoutes routes(TurnRouter router) => HostTurnRoutes(
    db: db,
    providerRegistry: registry,
    permissions: permissions,
    emitEvent: emit,
    gitEngine: GitEngine(),
    intelligence: HostIntelligenceHandler(
      db: db,
      lifeOsAdapter: LifeOsAdapter(),
    ),
    routing: HostRoutingHandler(
      configStore: router.configStore,
      router: router,
    ),
    turnFiles: TurnFilesStore(null),
    log: HostLog.none(),
  );

  Map<String, Object?> send(String text, {String provider = 'claudeCode'}) => {
    'conversationId': 'c',
    'text': text,
    'executeProvider': true,
    'provider': provider,
    'model': RoutingDecision.autoModelId,
    'nativeSessionId': provider == 'claudeCode' ? 'claude-old-session' : null,
    'workingDirectory': dir.path,
  };

  test('Auto never picks a provider whose CLI is not installed', () async {
    registry = ProviderRegistry()
      ..register(claude)
      ..register(codex = _FakeAdapter(ProviderKind.codex, available: false));
    final r = routes(codexRouter());
    await r.send(send('build it'));
    await _until(() => doneEvents().isNotEmpty);
    expect(codex.requests, isEmpty);
    expect(claude.requests.single.nativeSessionId, 'claude-old-session');
    final stored = (await db.getConversation('c'))!;
    expect(stored.provider, ProviderKind.claudeCode);
    final availability = ProviderAvailability(registry);
    expect(await availability.isAvailable(ProviderKind.codex), isFalse);
  });

  test('Stop while Auto is still routing: the turn never starts', () async {
    final gate = Completer<void>();
    final called = Completer<void>();
    final r = routes(codexRouter(gate: gate, called: called));
    final sending = r.send(send('build it'));
    await called.future;
    await r.cancel({'conversationId': 'c', 'provider': 'claudeCode'});
    gate.complete();
    await sending;
    await _until(() => doneEvents().isNotEmpty);
    expect(codex.requests, isEmpty);
    expect(claude.requests, isEmpty);
    expect(doneEvents().single['status'], ConversationStatus.idle.name);
    expect(await status(), ConversationStatus.idle);
    expect(r.turnQueue.isBusy('c'), isFalse);
  });

  test('Stop goes to the provider Auto chose, not the one the app sent; '
      'a stopped turn is idle, keeps its text and is not a failure', () async {
    codex
      ..hold = Completer<void>()
      ..script = (id) => [
        AgentEvent(
          conversationId: id,
          kind: AgentEventKind.textDelta,
          text: 'partial',
        ),
      ];
    final router = codexRouter();
    final r = routes(router);
    await r.send(send('build it'));
    await _until(() => codex.requests.isNotEmpty);
    await _until(() => events.any((e) => e.$2['text'] == 'partial'));
    await r.cancel({'conversationId': 'c', 'provider': 'claudeCode'});
    expect(codex.cancels, ['c']);
    expect(claude.cancels, isEmpty);
    await _until(() => doneEvents().isNotEmpty);
    expect(doneEvents().single['status'], ConversationStatus.idle.name);
    expect(await status(), ConversationStatus.idle);
    final texts = [for (final m in await db.listMessages('c')) m.text];
    expect(texts, contains('partial'));
    // Not escalated as a failed turn.
    final next = await router.decide(
      conversationId: 'c',
      prompt: 'p',
      workingDirectory: dir.path,
    );
    expect(next.note ?? '', isNot(contains('last turn failed')));
  });

  test('a provider that reports cancelled by itself ends the turn', () async {
    claude.script = (id) => [
      AgentEvent(conversationId: id, kind: AgentEventKind.cancelled),
    ];
    claude.hold = Completer<void>(); // never completes on its own
    final handler = HostAgentHandler(
      db: db,
      providerRegistry: registry,
      permissions: permissions,
      emitEvent: emit,
    );
    await handler.sendConversationMessage({...send('hi'), 'model': null});
    await _until(() => doneEvents().isNotEmpty);
    expect(await status(), ConversationStatus.idle);
  });

  test('setup failing on the first turn does not strand the conversation; '
      'a message queued meanwhile still runs', () async {
    final setup = Completer<String?>();
    var calls = 0;
    final handler = HostAgentHandler(
      db: db,
      providerRegistry: registry,
      permissions: permissions,
      emitEvent: emit,
      buildTurnContext: ({
        required conversationId,
        required provider,
        required workingDirectory,
        required prompt,
      }) => ++calls == 1 ? setup.future : Future.value(null),
    );
    final first = handler.sendConversationMessage({
      ...send('one'),
      'model': null,
    });
    await _until(() => calls == 1);
    await handler.sendConversationMessage({...send('two'), 'model': null});
    setup.completeError(StateError('context broke'));
    await expectLater(first, throwsStateError);
    await _until(() => claude.requests.any((r) => r.prompt == 'two'));
    await _until(() => !handler.turnQueue.isBusy('c'));
    expect(doneEvents().first['status'], ConversationStatus.failed.name);
    expect(await status(), ConversationStatus.completed);
  });

  test('a queued Auto turn continues on the provider the turn before it '
      'moved to', () async {
    codex.hold = Completer<void>();
    final r = routes(codexRouter());
    await r.send(send('one'));
    await _until(() => codex.requests.length == 1);
    // Sent while turn one runs, with the provider the app still shows.
    await r.send(send('two'));
    codex.hold!.complete();
    await _until(() => codex.requests.length == 2);
    final second = codex.requests[1];
    expect(second.nativeSessionId, 'codex-session');
    expect(second.systemPromptAppend ?? '', isNot(contains('Handoff')));
    expect(claude.requests, isEmpty);
  });

  test('deleting a conversation mid-turn stops the turn', () async {
    claude.hold = Completer<void>();
    final r = routes(codexRouter());
    final handler = HostConversationHandler(
      db: db,
      emitEvent: emit,
      nextId: (p) => p,
      turnFiles: r.turnFiles,
      cancelTurn: r.cancelTurn,
    );
    await r.send({...send('hi'), 'model': null});
    await _until(() => claude.requests.isNotEmpty);
    await handler.handle(HostMethods.conversationDelete, {'id': 'c'});
    expect(claude.cancels, ['c']);
    await _until(() => !r.turnQueue.isBusy('c'));
    expect(r.turnFiles.get('c'), isNull);
  });

  test('router.json is validated on load', () async {
    final file = File('${dir.path}/router.json')
      ..writeAsStringSync(
        '{"baseUrl": "http://192.168.1.5:1234/v1", "model": "m"}',
      );
    final loaded = await RouterConfigStore(file).load();
    expect(loaded.isConfigured, isFalse);
    file.writeAsStringSync(
      '{"baseUrl": "http://127.0.0.1:1234/v1", "model": "m", "timeoutMs": 0}',
    );
    expect((await RouterConfigStore(file).load()).isConfigured, isFalse);
  });
}
