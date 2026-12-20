import 'dart:async';

import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';

/// A connected Host whose git baseline waits until the test releases it,
/// like a large repository.
class _SlowGitHost extends HostClient {
  _SlowGitHost() : super(Uri.parse('ws://127.0.0.1:1/ws'));

  final baselines = <String, Completer<GitBaseline>>{};

  @override
  bool get isConnected => true;

  @override
  Future<List<Conversation>> listConversations(String projectId) async => [
    Conversation(
      id: 'conv-$projectId',
      projectId: projectId,
      title: 'Task',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    ),
  ];

  @override
  Future<
    ({List<ConversationMessage> messages, List<GitChangedFile>? turnFiles})
  >
  conversationHistory(String conversationId) async => (
    messages: [
      ConversationMessage(
        id: 'm1',
        conversationId: conversationId,
        role: 'user',
        text: 'hello from $conversationId',
        createdAt: DateTime.utc(2026),
      ),
    ],
    turnFiles: null,
  );

  final runnersByProject = <String, List<RunnerConfig>>{};

  @override
  Future<List<RunnerConfig>> listRunners(String projectId) async =>
      runnersByProject[projectId] ?? const [];

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async => const {'entries': <Object?>[]};

  @override
  Future<GitBaseline> captureBaseline({
    required String assignmentId,
    required String repositoryDir,
    required String executionDir,
    String? worktreePath,
  }) => (baselines[repositoryDir] = Completer<GitBaseline>()).future;
}

GitBaseline _baseline(String dir) => GitBaseline(
  assignmentId: 'a',
  repositoryDir: dir,
  executionDir: dir,
  branch: 'main',
  baseSha: 'abc',
  capturedAt: DateTime.utc(2026),
);

Project _project(String id) => Project(
  id: id,
  name: id,
  rootPath: '/nonexistent/$id',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

void main() {
  test(
    'switching projects shows the conversation without waiting on git',
    () async {
      final host = _SlowGitHost();
      final store = WorkspaceStore(host)
        ..projects.value = [_project('a'), _project('b')];

      await store.selectProject('a').timeout(const Duration(seconds: 1));
      expect(store.selectedConversationId.value, 'conv-a');
      expect(
        store.messagesByConversation.value['conv-a']!.single.text,
        'hello from conv-a',
      );
      expect(host.baselines['/nonexistent/a']!.isCompleted, isFalse);

      await store.selectProject('b').timeout(const Duration(seconds: 1));
      expect(store.selectedConversationId.value, 'conv-b');

      // Project a's slow git scan finishing late must not touch project b.
      host.baselines['/nonexistent/a']!.complete(_baseline('/nonexistent/a'));
      await pumpEventQueue();
      expect(store.activeBaseline.value, isNull);

      host.baselines['/nonexistent/b']!.complete(_baseline('/nonexistent/b'));
      await pumpEventQueue();
      expect(store.activeBaseline.value?.repositoryDir, '/nonexistent/b');
    },
  );

  test(
    'another project starts with an unfiltered, unfolded change list',
    () async {
      final host = _SlowGitHost();
      final store = WorkspaceStore(host)
        ..projects.value = [_project('a'), _project('b')];
      await store.selectProject('a');

      // Project a: reviewing one turn's file, with lib/ and test/ folded.
      store
        ..turnFileFilter.value = {'LICENSE'}
        ..collapsedChangedDirs.value = {'lib', 'test'}
        ..collapsedStagedDirs.value = {'lib'}
        ..selectedChangedFilePath.value = 'LICENSE'
        ..stagedFilePaths.value = {'README.md'};

      await store.selectProject('b');
      expect(store.turnFileFilter.value, isNull);
      expect(store.collapsedChangedDirs.value, isEmpty);
      expect(store.collapsedStagedDirs.value, isEmpty);
      expect(store.selectedChangedFilePath.value, isNull);
      expect(store.stagedFilePaths.value, isEmpty);

      // Opening a chat of another project from the list clears it too.
      store
        ..turnFileFilter.value = {'x'}
        ..collapsedChangedDirs.value = {'lib'};
      store.conversationsByProject.value = {
        ...store.conversationsByProject.value,
        'a': [
          Conversation(
            id: 'conv-a',
            projectId: 'a',
            title: 'A',
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        ],
      };
      await store.openConversation('conv-a');
      expect(store.selectedProjectId.value, 'a');
      expect(store.turnFileFilter.value, isNull);
      expect(store.collapsedChangedDirs.value, isEmpty);
    },
  );

  test(
    'opening a conversation in another project loads that project\'s runners',
    () async {
      final host = _SlowGitHost()
        ..runnersByProject['b'] = [
          const RunnerConfig(
            id: 'run-b',
            projectId: 'b',
            name: 'Flutter Runner',
            executable: 'flutter',
          ),
        ];
      final store = WorkspaceStore(host)
        ..projects.value = [_project('a'), _project('b')]
        ..conversationsByProject.value = {
          'a': [
            Conversation(
              id: 'conv-a',
              projectId: 'a',
              title: 'A',
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
            ),
          ],
          'b': [
            Conversation(
              id: 'conv-b',
              projectId: 'b',
              title: 'B',
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
            ),
          ],
        };

      await store.selectProject('a');
      await pumpEventQueue();
      expect(store.runnersByProject.value['b'], isNull);

      await store.openConversation('conv-b');
      await pumpEventQueue();
      expect(store.selectedProjectId.value, 'b');
      expect(store.runnersByProject.value['b']?.map((r) => r.id).toList(), [
        'run-b',
      ]);
    },
  );
}
