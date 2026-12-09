import 'dart:async';

import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_host_client.dart';

Project _project(String id) => Project(
  id: id,
  name: id,
  rootPath: '/work/$id',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

Conversation _conv(String id, {ConversationStatus? status}) => Conversation(
  id: id,
  projectId: 'p1',
  title: id,
  status: status ?? ConversationStatus.idle,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

ConversationMessage _saved(String id, String role, String text) =>
    ConversationMessage(
      id: id,
      conversationId: 'c1',
      role: role,
      text: text,
      createdAt: DateTime.utc(2026),
    );

void main() {
  addProjectTests();

  test(
    'a reconnect after a failed first connect loads and goes live',
    () async {
      final host = FakeHostClient(connected: false)
        ..failConnects = 1
        ..projectList = [_project('p1')]
        ..conversations = {
          'p1': [_conv('c1')],
        };
      final store = WorkspaceStore(host);

      await store.connect();
      expect(store.isConnected.value, isFalse);
      expect(store.connectionError.value, isNotNull);

      await store.reconnectIfNeeded();
      await pumpEventQueue();

      // Everything the first connect would have loaded is there.
      expect(store.isConnected.value, isTrue);
      expect(store.projects.value.single.id, 'p1');
      expect(store.selectedConversationId.value, 'c1');

      // Live updates arrive.
      host.emit(HostMethods.eventConversationUpdated, {
        'conversation': _conv('c2').toJson(),
      });
      await pumpEventQueue();
      expect(store.conversationsByProject.value['p1']!.map((c) => c.id), [
        'c1',
        'c2',
      ]);

      // And a later drop is noticed.
      host.drop();
      await pumpEventQueue();
      expect(store.isConnected.value, isFalse);
      store.dispose();
    },
  );

  group('switching back to a chat mid-reply', () {
    test('keeps the reply the Host has not saved yet', () async {
      final host = FakeHostClient()
        ..history = {
          'c1': [
            _saved('h1', 'user', 'earlier'),
            _saved('h2', 'assistant', 'earlier answer'),
            _saved('h3', 'user', 'fix the bug'),
            _saved('h4', 'tool', 'Used tool: Read'),
          ],
        };
      final store = WorkspaceStore(host)
        ..conversationsByProject.value = {
          'p1': [_conv('c1', status: ConversationStatus.working)],
        }
        ..messagesByConversation.value = {
          'c1': const [
            ChatEntry(id: 'h1', role: 'user', text: 'earlier'),
            ChatEntry(id: 'h2', role: 'assistant', text: 'earlier answer'),
            ChatEntry(id: 'user-1', role: 'user', text: 'fix the bug'),
            ChatEntry(id: 'msg-1', role: 'assistant', text: 'Looking.'),
            ChatEntry(id: 'tool-1', role: 'tool', text: 'Used tool: Read'),
            ChatEntry(
              id: 'msg-2',
              role: 'assistant',
              text: 'Found it',
              isStreaming: true,
            ),
          ],
        };

      await store.selectConversation('c1');

      final shown = store.messagesByConversation.value['c1']!;
      expect(shown.map((e) => e.text), [
        'earlier',
        'earlier answer',
        'fix the bug',
        'Looking.',
        'Used tool: Read',
        'Found it',
      ]);
      expect(shown.last.isStreaming, isTrue);
    });

    test('keeps the reply when a message was sent with "Send now"', () async {
      final host = FakeHostClient()
        ..history = {
          'c1': [
            _saved('h1', 'user', 'earlier'),
            _saved('h2', 'assistant', 'earlier answer'),
            _saved('h3', 'user', 'fix the bug'),
            _saved('h4', 'tool', 'Used tool: Read'),
            // Saved by the Host at once; it waits behind the running turn.
            _saved('h5', 'user', 'also add a test'),
          ],
        };
      final store = WorkspaceStore(host)
        ..conversationsByProject.value = {
          'p1': [_conv('c1', status: ConversationStatus.working)],
        }
        ..messagesByConversation.value = {
          'c1': const [
            ChatEntry(id: 'h1', role: 'user', text: 'earlier'),
            ChatEntry(id: 'h2', role: 'assistant', text: 'earlier answer'),
            ChatEntry(id: 'user-1', role: 'user', text: 'fix the bug'),
            ChatEntry(id: 'msg-1', role: 'assistant', text: 'Looking.'),
            ChatEntry(id: 'tool-1', role: 'tool', text: 'Used tool: Read'),
            ChatEntry(
              id: 'msg-2',
              role: 'assistant',
              text: 'Found it',
              isStreaming: true,
            ),
            ChatEntry(id: 'user-2', role: 'user', text: 'also add a test'),
          ],
        };

      await store.selectConversation('c1');

      expect(store.messagesByConversation.value['c1']!.map((e) => e.text), [
        'earlier',
        'earlier answer',
        'fix the bug',
        'Looking.',
        'Used tool: Read',
        'Found it',
        'also add a test',
      ]);
    });

    test('a finished chat shows exactly what the Host saved', () async {
      final host = FakeHostClient()
        ..history = {
          'c1': [
            _saved('h1', 'user', 'hi'),
            _saved('h2', 'assistant', 'hello'),
          ],
        };
      final store = WorkspaceStore(host)
        ..conversationsByProject.value = {
          'p1': [_conv('c1', status: ConversationStatus.completed)],
        }
        ..messagesByConversation.value = {
          'c1': const [
            ChatEntry(id: 'user-1', role: 'user', text: 'hi'),
            ChatEntry(id: 'msg-1', role: 'assistant', text: 'hel'),
            ChatEntry(id: 'msg-2', role: 'assistant', text: 'lo'),
          ],
        };

      await store.selectConversation('c1');

      expect(store.messagesByConversation.value['c1']!.map((e) => e.id), [
        'h1',
        'h2',
      ]);
    });
  });

  test(
    'a changed-files refresh for a project the user left is dropped',
    () async {
      final baseline = Completer<GitBaseline>();
      final host = _SlowBaselineHost(baseline);
      final store = WorkspaceStore(host)
        ..projects.value = [_project('a'), _project('b')]
        ..selectedProjectId.value = 'a';

      final refresh = store.refreshChangedFiles(forceBaseline: true);
      store.selectedProjectId.value = 'b';
      baseline.complete(
        GitBaseline(
          assignmentId: 'proj-a',
          repositoryDir: '/work/a',
          executionDir: '/work/a',
          branch: 'main',
          baseSha: 'abc',
          capturedAt: DateTime.utc(2026),
        ),
      );
      await refresh;

      expect(store.activeBaseline.value, isNull);
    },
  );
}

class _SlowBaselineHost extends FakeHostClient {
  _SlowBaselineHost(this.baseline);

  final Completer<GitBaseline> baseline;

  @override
  Future<GitBaseline> captureBaseline({
    required String assignmentId,
    required String repositoryDir,
    required String executionDir,
    String? worktreePath,
  }) => baseline.future;
}

void addProjectTests() {
  for (final eventFirst in [true, false]) {
    test(
      'adding a project lists it once, '
      '${eventFirst ? 'event before the reply' : 'reply before the event'}',
      () async {
        final host = FakeHostClient()
          ..eventFirst = eventFirst
          ..addedProject = _project('p9')
          ..conversations = {
            'p9': [_conv('c9').copyWith(projectId: 'p9')],
          };
        final store = WorkspaceStore(host);
        await store.connect();

        await store.addProject('/work/p9');
        if (!eventFirst) {
          host.emit(HostMethods.eventProjectUpdated, {
            'project': _project('p9').toJson(),
          });
          await Future<void>.delayed(Duration.zero);
        }

        expect(store.projects.value.where((p) => p.id == 'p9'), hasLength(1));
        expect(store.selectedProjectId.value, 'p9');
        expect(store.conversationsByProject.value['p9'], hasLength(1));
      },
    );
  }
}
