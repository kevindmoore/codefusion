import 'package:codefusion/features/conversation/chat_display_items.dart';
import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/conversation/tool_run_tile.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

ChatEntry _tool(String id, String name, String file) => ChatEntry(
  id: id,
  role: 'tool',
  text: 'Used tool: $name',
  toolDetails: '{"file_path":"/p/$file"}',
);

ChatEntry _bash(String id) => ChatEntry(
  id: id,
  role: 'tool',
  text: 'Used tool: Bash',
  toolDetails: '{"command":"ls","description":"List files"}',
);

const _said = ChatEntry(id: 'a1', role: 'assistant', text: 'Done with that.');

List<ChatEntry> get _turn => [
  _tool('e1', 'Edit', 'a.dart'),
  _tool('e2', 'Edit', 'b.dart'),
  _tool('r1', 'Read', 'c.dart'),
  _bash('b1'),
];

void main() {
  panelTests();
  group('collapsing finished tool runs', () {
    test('a run followed by assistant text folds into one line', () {
      final items = ChatDisplayItem.group(
        [..._turn, _said],
        collapseFinished: true,
        working: true,
      );
      expect(items, hasLength(2));
      final run = items.first as ToolRunItem;
      expect(run.entries, hasLength(4));
      expect(run.label, 'Used 4 tools: 2 edited, 1 read, 1 other');
      expect(items.last, isA<MessageItem>());
    });

    test('the run still being added to folds too, marked live', () {
      final items = ChatDisplayItem.group(
        [_said, ..._turn],
        collapseFinished: true,
        working: true,
      );
      expect(items, hasLength(2));
      final run = items.last as ToolRunItem;
      expect(run.live, isTrue);
      expect(run.label, 'Using 4 tools: 2 edited, 1 read, 1 other');
      expect(run.latestTitle, 'List files');
    });

    test('a growing run keeps one id, so it stays one tile', () {
      final two = ChatDisplayItem.group(
        _turn.take(2).toList(),
        collapseFinished: true,
        working: true,
      );
      final four = ChatDisplayItem.group(
        _turn,
        collapseFinished: true,
        working: true,
      );
      expect((two.single as ToolRunItem).id, (four.single as ToolRunItem).id);
    });

    test('the same trailing run is no longer live once the turn is done', () {
      final items = ChatDisplayItem.group(
        [_said, ..._turn],
        collapseFinished: true,
        working: false,
      );
      final run = items.whereType<ToolRunItem>().single;
      expect(run.live, isFalse);
      expect(run.label, startsWith('Used 4 tools'));
    });

    test('a single tool call is left alone', () {
      final items = ChatDisplayItem.group([
        _tool('e1', 'Edit', 'a.dart'),
        _said,
      ], collapseFinished: true);
      expect(items.every((i) => i is MessageItem), isTrue);
    });

    test('without the option, only reads fold, as before', () {
      final items = ChatDisplayItem.group([..._turn, _said]);
      expect(items.whereType<ToolRunItem>(), isEmpty);
    });
  });

  testWidgets('the folded line expands to each call', (tester) async {
    final run = ToolRunItem(id: 'e1', entries: _turn);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ToolRunTile(run: run, onOpenFileLink: (_, _) {}),
          ),
        ),
      ),
    );
    expect(
      find.text('Used 4 tools: 2 edited, 1 read, 1 other'),
      findsOneWidget,
    );
    expect(find.text('Edited a.dart'), findsNothing);

    await tester.tap(find.textContaining('Used 4 tools'));
    await tester.pumpAndSettle();
    expect(find.text('Edited a.dart'), findsOneWidget);
    expect(find.text('Edited b.dart'), findsOneWidget);
    expect(find.text('Read c.dart'), findsOneWidget);
    expect(find.text('List files'), findsOneWidget);
  });
}

void panelTests() {
  Future<void> pumpPanel(
    WidgetTester tester,
    ConversationStatus status, {
    bool textAfterTools = true,
  }) async {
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
          title: 'Work',
          status: status,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    };
    store.selectedConversationId.value = 'c1';
    store.messagesByConversation.value = {
      'c1': textAfterTools ? [..._turn, _said] : [_said, ..._turn],
    };
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationPanel(store: store, onReviewChanges: () {}),
        ),
      ),
    );
    // A working turn animates forever, so settle for a fixed time instead.
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('a finished turn shows one line, not every edit', (tester) async {
    await pumpPanel(tester, ConversationStatus.completed);
    expect(find.textContaining('Used 4 tools'), findsOneWidget);
    expect(find.text('Edited a.dart'), findsNothing);
  });

  testWidgets('the stretch being worked on is one header, then settles', (
    tester,
  ) async {
    await pumpPanel(tester, ConversationStatus.working, textAfterTools: false);
    // One counting header with the call in progress, not a row per edit.
    expect(find.textContaining('Using 4 tools'), findsOneWidget);
    expect(find.text('List files'), findsOneWidget);
    expect(find.text('Edited a.dart'), findsNothing);

    // The turn ends: the same header reads "Used" and drops the subtitle.
    await pumpPanel(
      tester,
      ConversationStatus.completed,
      textAfterTools: false,
    );
    expect(find.textContaining('Used 4 tools'), findsOneWidget);
    expect(find.textContaining('Using'), findsNothing);
    expect(find.text('List files'), findsNothing);
    expect(find.text('Edited a.dart'), findsNothing);
  });

  testWidgets('a stretch followed by text folds even mid-turn', (tester) async {
    await pumpPanel(tester, ConversationStatus.working);
    expect(find.textContaining('Used 4 tools'), findsOneWidget);
  });
}
