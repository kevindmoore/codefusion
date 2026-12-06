import 'package:codefusion/features/conversation/chat_display_items.dart';
import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

ChatEntry _read(String id, String path) => ChatEntry(
  id: id,
  role: 'tool',
  text: 'Used tool: Read',
  toolDetails: '{"file_path":"$path","offset":10}',
);

ChatEntry _edit(String id) => ChatEntry(
  id: id,
  role: 'tool',
  text: 'Used tool: Edit',
  toolDetails: '{"file_path":"/p/a.dart","old_string":"x","new_string":"y"}',
);

const _said = ChatEntry(id: 'a1', role: 'assistant', text: 'Looking now.');

void main() {
  group('ChatDisplayItem.group', () {
    test('folds consecutive reads and keeps everything else in order', () {
      final items = ChatDisplayItem.group([
        _said,
        _read('r1', '/p/a.dart'),
        _read('r2', '/p/a.dart'),
        _read('r3', '/p/b.dart'),
        _edit('e1'),
        _read('r4', '/p/c.dart'),
        _said,
      ]);
      expect(items.length, 5);
      final group = items[1] as ReadGroupItem;
      expect(group.paths.length, 3);
      expect(group.uniquePaths, ['/p/a.dart', '/p/b.dart']);
      expect(items[2], isA<MessageItem>());
      // A single read stays a normal row.
      expect(items[3], isA<MessageItem>());
    });

    test('an assistant message between reads splits the groups', () {
      final items = ChatDisplayItem.group([
        _read('r1', '/p/a.dart'),
        _read('r2', '/p/b.dart'),
        _said,
        _read('r3', '/p/c.dart'),
        _read('r4', '/p/d.dart'),
      ]);
      expect(items.whereType<ReadGroupItem>().length, 2);
    });
  });

  testWidgets('shows "Read N files" and lists the files when expanded', (
    tester,
  ) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    final now = DateTime.utc(2026);
    store.projects.value = [
      Project(
        id: 'p1',
        name: 'Demo',
        rootPath: '/tmp/demo',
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
          title: 'Reads',
          // Working: the reads are the stretch still being added to. Once
          // the turn is done they fold into one "Used N tools" line instead.
          status: ConversationStatus.working,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    };
    store.selectedConversationId.value = 'c1';
    store.messagesByConversation.value = {
      'c1': [
        _read('r1', '/p/alpha.dart'),
        _read('r2', '/p/alpha.dart'),
        _read('r3', '/p/beta.dart'),
      ],
    };
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationPanel(store: store, onReviewChanges: () {}),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Read 2 files'), findsOneWidget);
    expect(find.text('Read alpha.dart'), findsNothing);
    expect(find.text('beta.dart'), findsNothing);

    await tester.tap(find.text('Read 2 files'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('alpha.dart'), findsOneWidget);
    expect(find.text('beta.dart'), findsOneWidget);
  });
}
