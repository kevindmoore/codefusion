import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/host_service.dart';
import 'package:codefusion_host/src/turn_queue.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

/// Holds each turn open until the test releases it, and records the order
/// turns start and end in, plus the most turns ever running together.
class _GatedAdapter implements AiProviderAdapter {
  final gates = <String, Completer<void>>{};
  final log = <String>[];
  final sessions = <String?>[];
  var running = 0;
  var maxRunning = 0;

  @override
  ProviderCapabilities get capabilities => const ProviderCapabilities(
    kind: ProviderKind.claudeCode,
    displayName: 'Gated',
  );

  @override
  Future<bool> isAvailable() async => true;

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) async* {
    final prompt = request.prompt;
    running++;
    if (running > maxRunning) maxRunning = running;
    log.add('start:$prompt');
    sessions.add(request.nativeSessionId);
    yield AgentEvent(
      conversationId: request.conversationId,
      kind: AgentEventKind.sessionBound,
      nativeSessionId: 'session-after-$prompt',
    );
    await (gates[prompt] ??= Completer<void>()).future;
    log.add('end:$prompt');
    running--;
    yield AgentEvent(
      conversationId: request.conversationId,
      kind: AgentEventKind.completed,
    );
  }

  @override
  Future<void> cancel(String conversationId) async {}
}

void main() {
  group('ConversationTurnQueue', () {
    test('holds later requests in order and clears them on cancel', () {
      final q = ConversationTurnQueue();
      expect(q.isBusy('c'), isFalse);
      q.markBusy('c');
      expect(q.isBusy('c'), isTrue);
      expect(q.enqueue('c', {'text': 'a'}), 1);
      expect(q.enqueue('c', {'text': 'b'}), 2);
      expect(q.waitingCount('c'), 2);
      expect(q.waitingCount('other'), 0);
      expect(q.takeNext('c')!['text'], 'a');
      expect(q.clearWaiting('c'), 1);
      expect(q.takeNext('c'), isNull);
      q.markIdle('c');
      expect(q.isBusy('c'), isFalse);
    });
  });

  group('a message sent while a turn is running', () {
    late CodeFusionDatabase db;
    late CodeFusionHostService host;
    late HostClient client;
    late _GatedAdapter adapter;
    late Directory logDir;
    late List<HostEnvelope> events;
    late StreamSubscription<HostEnvelope> sub;

    setUp(() async {
      logDir = await Directory.systemTemp.createTemp('cf_queue_');
      db = CodeFusionDatabase(NativeDatabase.memory());
      adapter = _GatedAdapter();
      host = CodeFusionHostService(
        db: db,
        providerRegistry: ProviderRegistry()..register(adapter),
        hostLogPath: '${logDir.path}/host.log',
      );
      await host.start();
      client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
      await client.connect();
      events = [];
      sub = client.events.listen(events.add);
    });

    tearDown(() async {
      await sub.cancel();
      await client.dispose();
      await host.stop();
      await db.close();
      await logDir.delete(recursive: true);
    });

    Future<void> send(String convId, String text) => client.sendMessage(
      convId,
      text,
      executeProvider: true,
      provider: ProviderKind.claudeCode,
      workingDirectory: Directory.systemTemp.path,
    );

    List<String> statuses(String convId) => [
      for (final e in events)
        if (e.method == HostMethods.eventAgentDelta &&
            e.payload['conversationId'] == convId &&
            e.payload['status'] != null)
          e.payload['status'] as String,
    ];

    Future<void> until(bool Function() test) async {
      final end = DateTime.now().add(const Duration(seconds: 5));
      while (!test()) {
        if (DateTime.now().isAfter(end)) fail('timed out waiting');
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }

    test(
      'an app update with a stale status cannot mark a running turn done',
      () async {
        final project = await client.addProject(Directory.systemTemp.path);
        final conv = (await client.listConversations(project.id)).first;

        await send(conv.id, 'first');
        await until(() => adapter.log.contains('start:first'));

        // A rename from an app holding an old copy marked completed.
        final saved = await client.updateConversation(
          conv.copyWith(title: 'Renamed', status: ConversationStatus.completed),
        );
        expect(saved.title, 'Renamed');
        expect(saved.status, ConversationStatus.working);
        expect((await db.getConversation(conv.id))!.status.name, 'working');

        (adapter.gates['first'] ??= Completer<void>()).complete();
        await until(() => statuses(conv.id).contains('completed'));
        expect((await db.getConversation(conv.id))!.status.name, 'completed');
      },
    );

    test('waits, never overlaps, and is not shown done early', () async {
      final project = await client.addProject(Directory.systemTemp.path);
      final conv = (await client.listConversations(project.id)).first;

      await send(conv.id, 'first');
      await until(() => adapter.log.contains('start:first'));
      await send(conv.id, 'second');
      await Future<void>.delayed(const Duration(milliseconds: 150));

      // The second message did not start a second process.
      expect(adapter.log, ['start:first']);
      expect(adapter.maxRunning, 1);
      expect(
        events.any(
          (e) =>
              e.method == HostMethods.eventAgentDelta &&
              e.payload['role'] == 'routing' &&
              '${e.payload['text']}'.startsWith('Queued'),
        ),
        isTrue,
        reason: 'the queued message is announced in the transcript',
      );

      // The first turn ends: the conversation stays working, not completed.
      (adapter.gates['first'] ??= Completer<void>()).complete();
      await until(() => adapter.log.contains('start:second'));
      expect(adapter.log, ['start:first', 'end:first', 'start:second']);
      expect(statuses(conv.id), isNot(contains('completed')));
      expect((await db.getConversation(conv.id))!.status.name, 'working');
      // The second turn resumes the session the first one bound.
      expect(adapter.sessions.last, 'session-after-first');

      (adapter.gates['second'] ??= Completer<void>()).complete();
      await until(() => statuses(conv.id).contains('completed'));
      expect(adapter.maxRunning, 1);
      expect((await db.getConversation(conv.id))!.status.name, 'completed');

      // Free again: a later message runs at once.
      await send(conv.id, 'third');
      await until(() => adapter.log.contains('start:third'));
      (adapter.gates['third'] ??= Completer<void>()).complete();
      await until(
        () => statuses(conv.id).where((s) => s == 'completed').length == 2,
      );
    });
  });
}
