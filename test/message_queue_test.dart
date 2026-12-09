import 'package:codefusion/features/home/state/workspace_message_queue.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_host_client.dart';

Conversation _conv(
  ConversationStatus status, {
  String id = 'c1',
  String projectId = 'p1',
  String title = 'Task',
  ProviderKind provider = ProviderKind.claudeCode,
  String? model,
  String? session,
}) => Conversation(
  id: id,
  projectId: projectId,
  title: title,
  status: status,
  provider: provider,
  model: model,
  nativeSessionId: session,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

Project _project(String id) => Project(
  id: id,
  name: id,
  rootPath: '/work/$id',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

WorkspaceStore _store(ConversationStatus status, {FakeHostClient? host}) =>
    WorkspaceStore(host ?? FakeHostClient())
      ..conversationsByProject.value = {
        'p1': [_conv(status)],
      };

List<String> _userTexts(WorkspaceStore s, [String cid = 'c1']) => [
  for (final e in s.messagesByConversation.value[cid] ?? const [])
    if (e.role == 'user') e.text,
];

void main() {
  test(
    'a message queued during a turn waits, then goes out when it ends',
    () async {
      final store = _store(ConversationStatus.working);

      await store.queueMessage('c1', 'first');
      await store.queueMessage('c1', 'second');
      expect(store.queuedMessages('c1'), ['first', 'second']);
      expect(_userTexts(store), isEmpty);

      store.handleAgentDelta({
        'conversationId': 'c1',
        'done': true,
        'status': 'completed',
      });
      await pumpEventQueue();

      // One message per finished turn, in the order they were queued.
      expect(_userTexts(store), ['first']);
      expect(store.queuedMessages('c1'), ['second']);
    },
  );

  test('Send now during a turn asks the Host to stop it; queued messages '
      'never do', () async {
    final host = FakeHostClient();
    final store = _store(ConversationStatus.working, host: host);

    await store.sendMessage('c1', 'now please');
    expect(_userTexts(store), ['now please']);
    expect(host.interrupts, [true]);

    await store.queueMessage('c1', 'after');
    store.handleAgentDelta({
      'conversationId': 'c1',
      'done': true,
      'status': 'completed',
    });
    await pumpEventQueue();
    expect(_userTexts(store), ['now please', 'after']);
    expect(host.interrupts, [true, false]);
  });

  test('queueing with nothing running just sends', () async {
    final store = _store(ConversationStatus.idle);

    await store.queueMessage('c1', 'hello');

    expect(_userTexts(store), ['hello']);
    expect(store.queuedMessages('c1'), isEmpty);
  });

  test('a queued message can be removed before it is sent', () async {
    final store = _store(ConversationStatus.working);
    await store.queueMessage('c1', 'a');
    await store.queueMessage('c1', 'b');

    store.removeQueuedMessage('c1', 0);

    expect(store.queuedMessages('c1'), ['b']);
  });

  test('a failed turn leaves the queue alone', () async {
    final store = _store(ConversationStatus.working);
    await store.queueMessage('c1', 'later');

    store.handleAgentDelta({
      'conversationId': 'c1',
      'done': true,
      'status': 'failed',
    });
    await pumpEventQueue();

    expect(_userTexts(store), isEmpty);
    expect(store.queuedMessages('c1'), ['later']);
  });

  test('a queued message stays queued when sending it fails', () async {
    final host = FakeHostClient()..sendError = StateError('Host refused');
    final store = _store(ConversationStatus.working, host: host);
    await store.queueMessage('c1', 'keep me');

    store.handleAgentDelta({
      'conversationId': 'c1',
      'done': true,
      'status': 'completed',
    });
    await pumpEventQueue();

    expect(store.queuedMessages('c1'), ['keep me']);
    // Nothing looks sent that wasn't.
    expect(_userTexts(store), isEmpty);

    host.sendError = null;
    await store.sendNextQueued('c1');
    expect(host.sent.single.text, 'keep me');
    expect(store.queuedMessages('c1'), isEmpty);
  });

  test(
    'a turn that ended during a disconnect drains after reconnect',
    () async {
      final host = FakeHostClient()
        ..projectList = [_project('p1')]
        ..conversations = {
          'p1': [_conv(ConversationStatus.completed)],
        };
      final store = WorkspaceStore(host);
      await store.connect();
      store.conversationsByProject.value = {
        'p1': [_conv(ConversationStatus.working)],
      };
      await store.queueMessage('c1', 'next');

      // The completion event is lost with the connection.
      host.drop();
      await store.reconnectIfNeeded();
      await pumpEventQueue();

      expect(host.sent.map((m) => m.text), ['next']);
      expect(store.queuedMessages('c1'), isEmpty);
      store.dispose();
    },
  );

  test('a message sent offline waits and goes out after reconnect', () async {
    final host = FakeHostClient()
      ..projectList = [_project('p1')]
      ..conversations = {
        'p1': [_conv(ConversationStatus.idle)],
      };
    final store = WorkspaceStore(host);
    await store.connect();
    host.drop();

    await store.sendMessage('c1', 'typed offline');
    expect(store.queuedMessages('c1'), ['typed offline']);
    expect(host.sent, isEmpty);

    await store.reconnectIfNeeded();
    await pumpEventQueue();
    expect(host.sent.map((m) => m.text), ['typed offline']);
    expect(store.queuedMessages('c1'), isEmpty);
    store.dispose();
  });

  test('a queued message the Host took before the connection dropped '
      'is not run twice', () async {
    final host = FakeHostClient()
      ..lostAnswerError = StateError('Connection to Host closed');
    final store = _store(ConversationStatus.working, host: host);
    await store.queueMessage('c1', 'only once');
    await store.queueMessage('c1', 'after it');

    store.handleAgentDelta({
      'conversationId': 'c1',
      'done': true,
      'status': 'completed',
    });
    await pumpEventQueue();
    // The answer was lost, so the app still holds it, in order.
    expect(store.queuedMessages('c1'), ['only once', 'after it']);

    await store.sendNextQueued('c1');
    // Resent with the same id, so the Host knew it.
    expect(host.clientIds, hasLength(2));
    expect(host.clientIds.first, isNotNull);
    expect(host.clientIds.last, host.clientIds.first);
    expect(host.sent.map((m) => m.text), ['only once']);
    expect(store.queuedMessages('c1'), ['after it']);
  });

  test('a manual connect sends messages queued while offline', () async {
    final host = FakeHostClient(connected: false)
      ..projectList = [_project('p1')]
      ..conversations = {
        'p1': [_conv(ConversationStatus.idle)],
      };
    final store = WorkspaceStore(host);
    await store.sendMessage('c1', 'typed before connecting');
    expect(host.sent, isEmpty);

    await store.connect();
    await pumpEventQueue();

    expect(host.sent.map((m) => m.text), ['typed before connecting']);
    expect(store.queuedMessages('c1'), isEmpty);
    store.dispose();
  });

  test(
    "a queue drained in the background uses its own chat's settings",
    () async {
      final host = FakeHostClient();
      final store = WorkspaceStore(host)
        ..projects.value = [_project('p1'), _project('p2')]
        ..conversationsByProject.value = {
          'p1': [
            _conv(
              ConversationStatus.working,
              title: 'New Conversation',
              provider: ProviderKind.codex,
              model: 'gpt-a',
              session: 'sess-a',
            ),
          ],
          'p2': [
            _conv(
              ConversationStatus.idle,
              id: 'c2',
              projectId: 'p2',
              title: 'Other chat',
              provider: ProviderKind.claudeCode,
              model: 'opus',
              session: 'sess-b',
            ),
          ],
        };
      await store.queueMessage('c1', 'from chat A');
      // The user moves to chat B in another project.
      store.selectedProjectId.value = 'p2';
      store.selectedConversationId.value = 'c2';

      store.handleAgentDelta({
        'conversationId': 'c1',
        'done': true,
        'status': 'completed',
      });
      await pumpEventQueue();

      final sent = host.sent.single;
      expect(sent.conversationId, 'c1');
      expect(sent.provider, ProviderKind.codex);
      expect(sent.model, 'gpt-a');
      expect(sent.nativeSessionId, 'sess-a');
      expect(sent.workingDirectory, '/work/p1');
      // Chat A is the one auto-titled; chat B keeps its name.
      expect(host.renamed.single.id, 'c1');
      expect(host.renamed.single.title, 'from chat A');
      expect(store.conversationById('c2')!.title, 'Other chat');
    },
  );
}
