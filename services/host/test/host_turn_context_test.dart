import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/host_service.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:intelligence/intelligence.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

/// Records each turn request and completes immediately.
class _RecordingAdapter implements AiProviderAdapter {
  final requests = StreamController<ProviderTurnRequest>.broadcast();

  @override
  ProviderCapabilities get capabilities => const ProviderCapabilities(
    kind: ProviderKind.claudeCode,
    displayName: 'Recording',
  );

  @override
  Future<bool> isAvailable() async => true;

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) {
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

void main() {
  late Directory lifeosDir;
  late CodeFusionDatabase db;
  late CodeFusionHostService host;
  late HostClient client;
  late _RecordingAdapter adapter;

  setUp(() async {
    lifeosDir = await Directory.systemTemp.createTemp('cf_lifeos_');
    await File('${lifeosDir.path}/LIFEOS_SYSTEM_PROMPT.md')
        .writeAsString('LIFEOS-CONSTITUTION-MARKER');
    db = CodeFusionDatabase(NativeDatabase.memory());
    adapter = _RecordingAdapter();
    host = CodeFusionHostService(
      db: db,
      providerRegistry: ProviderRegistry()..register(adapter),
      lifeOsAdapter: LifeOsAdapter(lifeosRoot: lifeosDir.path),
    );
    await host.start();
    client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
    await client.connect();
  });

  tearDown(() async {
    await client.dispose();
    await host.stop();
    await db.close();
    await lifeosDir.delete(recursive: true);
  });

  Future<ProviderTurnRequest> sendTurn(String conversationId, String text) {
    final next = adapter.requests.stream.first;
    unawaited(
      client.sendMessage(
        conversationId,
        text,
        executeProvider: true,
        provider: ProviderKind.claudeCode,
        workingDirectory: Directory.systemTemp.path,
      ),
    );
    return next.timeout(const Duration(seconds: 5));
  }

  MemoryEntry memory(String id, String? projectId, String title, String body) =>
      MemoryEntry(
        id: id,
        projectId: projectId,
        scope: MemoryScope.projectArchitecture,
        title: title,
        content: body,
        source: 'codefusion',
        updatedAt: DateTime.now().toUtc(),
      );

  test('turn carries project memory; LifeOS only when enabled', () async {
    final project = await client.addProject('/tmp/cf-ctx-a');
    final other = await client.addProject('/tmp/cf-ctx-b');
    final conv = (await client.listConversations(project.id)).first;
    await client.saveMemory(
      memory('m1', project.id, 'State', 'Use signals, never BLoC'),
    );
    await client.saveMemory(
      memory('m2', other.id, 'Other', 'OTHER-PROJECT-SECRET'),
    );

    final off = await sendTurn(conv.id, 'add a settings screen');
    expect(off.prompt, 'add a settings screen');
    expect(off.systemPromptAppend, contains('Use signals, never BLoC'));
    expect(off.systemPromptAppend, isNot(contains('OTHER-PROJECT-SECRET')));
    expect(off.systemPromptAppend, isNot(contains('LIFEOS-CONSTITUTION')));

    await client.configureIntelligence(
      enabled: true,
      mode: IntelligenceMode.wrapped,
    );
    final on = await sendTurn(conv.id, 'add a settings screen');
    expect(on.systemPromptAppend, startsWith('LIFEOS-CONSTITUTION-MARKER'));
    expect(on.systemPromptAppend, contains('Use signals, never BLoC'));
  });

  test(
    'turn has no context when there is no memory and LifeOS is off',
    () async {
      final project = await client.addProject('/tmp/cf-ctx-empty');
      final conv = (await client.listConversations(project.id)).first;
      final req = await sendTurn(conv.id, 'hello');
      expect(req.systemPromptAppend, isNull);
    },
  );
}
