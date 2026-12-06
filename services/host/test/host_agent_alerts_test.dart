import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/host_service.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

class _AlertEmittingAdapter implements AiProviderAdapter {
  @override
  ProviderCapabilities get capabilities => const ProviderCapabilities(
    kind: ProviderKind.claudeCode,
    displayName: 'AlertTest',
    supportsInteractivePermissions: true,
  );

  @override
  Future<bool> isAvailable() async => true;

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) async* {
    yield AgentEvent(
      conversationId: request.conversationId,
      kind: AgentEventKind.toolError,
      toolName: 'Bash',
      toolInput: '{"command":"npm test"}',
      errorMessage: 'npm test exited with code 1',
    );
    yield AgentEvent(
      conversationId: request.conversationId,
      kind: AgentEventKind.toolError,
      toolName: 'Bash',
      toolInput: '{"command":"rm -rf build"}',
      errorMessage: 'Denied in CodeFusion, by the user. Do not retry.',
    );
    final approved =
        await (request.onPermissionRequest?.call(
              'perm-req-1',
              'Bash',
              '{"command":"npm run build"}',
            ) ??
            Future.value(false));
    yield AgentEvent(
      conversationId: request.conversationId,
      kind: AgentEventKind.textDelta,
      text: approved ? 'Approved!' : 'Denied!',
    );
    yield AgentEvent(
      conversationId: request.conversationId,
      kind: AgentEventKind.completed,
    );
  }

  @override
  Future<void> cancel(String conversationId) async {}
}

void main() {
  late CodeFusionDatabase db;
  late CodeFusionHostService host;
  late HostClient client;
  late Directory logDir;

  setUp(() async {
    logDir = await Directory.systemTemp.createTemp('cf_alerts_');
    db = CodeFusionDatabase(NativeDatabase.memory());
    host = CodeFusionHostService(
      db: db,
      providerRegistry: ProviderRegistry()..register(_AlertEmittingAdapter()),
      hostLogPath: '${logDir.path}/host.log',
    );
    await host.start();
    client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
    await client.connect();
  });

  tearDown(() async {
    await client.dispose();
    await host.stop();
    await db.close();
    await logDir.delete(recursive: true);
  });

  test('emits agent.error and waitingForPermission transitions', () async {
    final project = await client.addProject(Directory.systemTemp.path);
    final conv = (await client.listConversations(project.id)).first;

    final events = <HostEnvelope>[];
    final doneCompleter = Completer<void>();
    final sub = client.events.listen((env) {
      events.add(env);
      if (env.method == HostMethods.eventPermissionRequested) {
        final reqId = env.payload['requestId'] as String;
        unawaited(client.respondToPermission(reqId, true));
      }
      if (env.method == HostMethods.eventAgentDelta &&
          env.payload['done'] == true &&
          !doneCompleter.isCompleted) {
        doneCompleter.complete();
      }
    });

    await client.sendMessage(
      conv.id,
      'run build',
      executeProvider: true,
      provider: ProviderKind.claudeCode,
      workingDirectory: Directory.systemTemp.path,
    );
    await doneCompleter.future.timeout(const Duration(seconds: 5));
    await sub.cancel();

    final errorEvents = events
        .where((e) => e.method == HostMethods.eventAgentError)
        .toList();
    expect(errorEvents, hasLength(2));
    final errorEvent = errorEvents.first;
    expect(errorEvent.payload['conversationId'], conv.id);
    expect(errorEvent.payload['toolName'], 'Bash');
    expect(errorEvent.payload['message'], 'npm test exited with code 1');
    expect(errorEvent.payload['kind'], 'tool');
    expect(errorEvents.last.payload['title'], 'Permission denied: Bash');

    // Every prompt is announced as settled so other clients drop their card.
    final requested = events
        .where((e) => e.method == HostMethods.eventPermissionRequested)
        .map((e) => e.payload['requestId'])
        .toList();
    final resolved = events
        .where((e) => e.method == HostMethods.eventPermissionResolved)
        .map((e) => e.payload['requestId'])
        .toList();
    expect(requested, isNotEmpty);
    expect(resolved, requested);

    // A real failure is logged as an error; a denial is the user's choice
    // and is logged as a warning.
    final log = File('${logDir.path}/host.log').readAsStringSync();
    expect(log, contains('ERROR [tool] Tool error: Bash'));
    expect(log, contains('npm test exited with code 1'));
    expect(log, contains('WARN [denied] Permission denied: Bash'));
    expect(log, isNot(contains('ERROR [tool] Permission denied')));

    final statuses = events
        .where(
          (e) =>
              e.method == HostMethods.eventAgentDelta &&
              e.payload['status'] != null,
        )
        .map((e) => e.payload['status'] as String)
        .toList();
    expect(
      statuses,
      containsAllInOrder([
        ConversationStatus.working.name,
        ConversationStatus.waitingForPermission.name,
        ConversationStatus.working.name,
        ConversationStatus.completed.name,
      ]),
    );
  });
}
