import 'dart:convert';

import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/conversation/turn_changed_files_card.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

GitChangedFile _file(String path) =>
    GitChangedFile(path: path, status: 'M', additions: 1, deletions: 0);

void main() {
  late FakeHostClient host;
  late WorkspaceStore store;

  setUp(() {
    host = FakeHostClient();
    store = WorkspaceStore(host);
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
          title: 'Chat',
          provider: ProviderKind.claudeCode,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    };
    store.selectedConversationId.value = 'c1';
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationPanel(store: store, onReviewChanges: () {}),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> turn(WidgetTester tester, List<String> changed) async {
    store.handleAgentDelta({
      'conversationId': 'c1',
      'status': 'working',
      'done': false,
    });
    await tester.pump();
    store.handleAgentDelta({
      'conversationId': 'c1',
      'status': 'completed',
      'text': '',
      'done': true,
      'turnChangedFiles': [for (final p in changed) _file(p).toJson()],
    });
    await tester.pump();
  }

  testWidgets('each turn keeps its own list, in its own place', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(tester);
    Future<void> ask(String text, List<String> changed) async {
      store.handleAgentDelta({
        'conversationId': 'c1',
        'role': 'user',
        'text': text,
        'done': false,
      });
      await turn(tester, changed);
    }

    await ask('first', ['lib/a.dart', 'lib/b.dart']);
    await ask('a question', []);
    await ask('second', ['lib/c.dart']);

    final first = find.text('Changed Files on This Turn (2)');
    final second = find.text('Changed Files on This Turn (1)');
    expect(first, findsOneWidget);
    expect(second, findsOneWidget);
    Finder said(String text) => find.textContaining(text, findRichText: true);
    double y(Finder f) => tester.getTopLeft(f).dy;
    expect(y(said('first').first), lessThan(y(first)));
    expect(y(first), lessThan(y(said('a question').first)));
    expect(y(said('second').first), lessThan(y(second)));

    // Reviewing the older turn shows its files only.
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: first,
          matching: find.byType(TurnChangedFilesCard),
        ),
        matching: find.text('Review'),
      ),
    );
    await tester.pump();
    expect(store.turnFileFilter.value, {'lib/a.dart', 'lib/b.dart'});
  });

  testWidgets('saved lists are drawn once each when a chat is opened', (
    tester,
  ) async {
    ConversationMessage message(int i, String role, String text, [String? d]) =>
        ConversationMessage(
          id: 'm$i',
          conversationId: 'c1',
          role: role,
          text: text,
          toolDetails: d,
          createdAt: DateTime.utc(2026, 1, 1, 0, i),
        );
    String files(String path) => jsonEncode([_file(path).toJson()]);
    host
      ..history = {
        'c1': [
          message(1, 'user', 'one'),
          message(2, 'assistant', 'did one'),
          message(3, 'files', 'Changed 1 file', files('lib/a.dart')),
          message(4, 'user', 'two'),
          message(5, 'assistant', 'did two'),
          message(6, 'files', 'Changed 1 file', files('lib/b.dart')),
        ],
      }
      ..turnFiles = {
        'c1': [_file('lib/b.dart')],
      };
    await store.selectConversation('c1');
    await pump(tester);
    expect(find.byType(TurnChangedFilesCard), findsNWidgets(2));
    expect(find.text('lib/a.dart'), findsOneWidget);
    expect(find.text('lib/b.dart'), findsOneWidget);
    expect(find.text('Changed 1 file'), findsNothing);
  });

  testWidgets('an older Host\'s single list still shows', (tester) async {
    host.turnFiles = {
      'c1': [_file('lib/a.dart')],
    };
    await store.selectConversation('c1');
    await pump(tester);
    expect(find.byType(TurnChangedFilesCard), findsOneWidget);
  });

  testWidgets('a chat that never changed a file shows no list', (tester) async {
    await pump(tester);
    await turn(tester, []);
    expect(find.byType(TurnChangedFilesCard), findsNothing);
  });

  test('lists are left out of a handoff to another provider', () {
    expect(
      ChatEntry.handoffLines(const [
        ChatEntry(id: '1', role: 'user', text: 'hi'),
        ChatEntry(id: '2', role: 'files', text: 'Changed 1 file'),
      ]),
      ['user: hi'],
    );
  });
}
