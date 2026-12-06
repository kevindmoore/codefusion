import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/conversation/turn_edited_files.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

const _a = GitChangedFile(
  path: 'lib/a.dart',
  status: 'M',
  additions: 3,
  deletions: 1,
);
const _b = GitChangedFile(
  path: 'lib/b.dart',
  status: 'M',
  additions: 1,
  deletions: 0,
);
const _old = GitChangedFile(
  path: 'lib/old.dart',
  status: 'M',
  additions: 9,
  deletions: 9,
);

ChatEntry _edit(String id, String path, {String tool = 'Edit'}) => ChatEntry(
  id: id,
  role: 'tool',
  text: 'Used tool: $tool',
  toolDetails: '{"file_path":"$path"}',
);

const _user = ChatEntry(id: 'u', role: 'user', text: 'do it');
const _said = ChatEntry(id: 'a', role: 'assistant', text: 'Done.');

void main() {
  group('turnFilesFromTranscript', () {
    List<GitChangedFile>? run(List<ChatEntry> entries) =>
        turnFilesFromTranscript(
          entries: entries,
          changed: const [_a, _b, _old],
          projectRoot: '/proj',
        );

    test('lists the changed files the latest turn edited or wrote', () {
      final files = run([
        _user,
        _edit('1', '/proj/lib/a.dart'),
        _edit('2', '/proj/lib/b.dart', tool: 'Write'),
        _said,
      ]);
      expect(files, [_a, _b]);
    });

    test('ignores earlier turns and files that are no longer changed', () {
      final files = run([
        _user,
        _edit('1', '/proj/lib/old.dart'),
        _said,
        const ChatEntry(id: 'u2', role: 'user', text: 'again'),
        _edit('2', '/proj/lib/a.dart'),
        _edit('3', '/proj/lib/gone.dart'),
      ]);
      expect(files, [_a]);
    });

    test('is unknown, not empty, when the transcript shows no edits', () {
      expect(run([_user, _said]), isNull);
      // A read is not an edit.
      expect(
        run([
          _user,
          const ChatEntry(
            id: 'r',
            role: 'tool',
            text: 'Used tool: Read',
            toolDetails: '{"file_path":"/proj/lib/a.dart"}',
          ),
        ]),
        isNull,
      );
    });
  });

  testWidgets('Review Changes scopes to the turn even with no Host record', (
    tester,
  ) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    final now = DateTime.utc(2026);
    store.projects.value = [
      Project(
        id: 'p1',
        name: 'Demo',
        rootPath: '/proj',
        createdAt: now,
        updatedAt: now,
      ),
    ];
    store.selectedProjectId.value = 'p1';
    store.conversationsByProject.value = {
      'p1': [
        Conversation(
          id: 'c1',
          projectId: 'p1',
          title: 'Work',
          status: ConversationStatus.completed,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    };
    store.selectedConversationId.value = 'c1';
    store.changedFiles.value = const [_a, _b, _old];
    store.messagesByConversation.value = {
      'c1': [_user, _edit('1', '/proj/lib/a.dart'), _said],
    };
    // No entry in turnChangedFilesByConversation: the Host kept nothing.
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationPanel(store: store, onReviewChanges: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Review Changes'));
    await tester.pumpAndSettle();
    expect(store.turnFileFilter.value, {'lib/a.dart'});
  });
}
