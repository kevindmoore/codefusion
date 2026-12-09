import 'dart:convert';

import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/conversation/question_card.dart';
import 'package:codefusion/features/home/state/agent_question.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

const _deletions =
    'Deleting files in the new ~/Projects/FlutterApps/ai-bridge copy (rm) was '
    'just denied by a saved permission rule. How should I handle deletions?';

/// An agent's question as the Host sends it.
final _questionJson = jsonEncode({
  'questions': [
    {
      'question': _deletions,
      'header': 'Deletions',
      'options': [
        {
          'label': 'Allow rm in ai-bridge',
          'description': 'You approve rm commands scoped to the new folder.',
        },
        {
          'label': 'Give me a list',
          'description': 'I keep editing and hand you one rm command.',
        },
      ],
      'multiSelect': false,
    },
  ],
});

PendingPermission _question({String id = 'q1', String? json}) =>
    PendingPermission(
      requestId: id,
      conversationId: 'c1',
      toolName: PendingPermission.questionTool,
      description: json ?? _questionJson,
    );

WorkspaceStore _store(FakeHostClient host) {
  final store = WorkspaceStore(host);
  store.projects.value = [
    Project(
      id: 'p1',
      name: 'Demo',
      rootPath: '/tmp/demo',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    ),
  ];
  store.selectedProjectId.value = 'p1';
  store.conversationsByProject.value = {
    'p1': [
      Conversation(
        id: 'c1',
        projectId: 'p1',
        title: 'Chat',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    ],
  };
  store.selectedConversationId.value = 'c1';
  return store;
}

Future<void> _pump(WidgetTester tester, WorkspaceStore store) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationPanel(store: store, onReviewChanges: () {}),
        ),
      ),
    );

void main() {
  group('AgentQuestion.parseAll', () {
    test('reads the question, tag, choices and their descriptions', () {
      final questions = AgentQuestion.parseAll(_questionJson);
      expect(questions, hasLength(1));
      final q = questions.single;
      expect(q.question, _deletions);
      expect(q.header, 'Deletions');
      expect(q.multiSelect, isFalse);
      expect(
        [for (final o in q.options) o.label],
        ['Allow rm in ai-bridge', 'Give me a list'],
      );
      expect(q.options.last.description, contains('one rm command'));
    });

    test('keeps what is readable of a malformed request', () {
      expect(AgentQuestion.parseAll('not json'), isEmpty);
      expect(AgentQuestion.parseAll('{"questions": "none"}'), isEmpty);
      final partial = AgentQuestion.parseAll(
        jsonEncode({
          'questions': [
            'junk',
            {'question': ''},
            {
              'question': 'Which?',
              'multiSelect': true,
              'options': [
                'Plain',
                {'label': ''},
                {'label': 'Fancy'},
              ],
            },
          ],
        }),
      );
      expect(partial, hasLength(1));
      expect(partial.single.multiSelect, isTrue);
      expect(
        [for (final o in partial.single.options) o.label],
        ['Plain', 'Fancy'],
      );
    });
  });

  group('question in the conversation', () {
    testWidgets('shows the question with choices, not Allow or Deny', (
      tester,
    ) async {
      final store = _store(FakeHostClient());
      store.pendingPermissions.value = [_question()];
      await _pump(tester, store);

      expect(find.text('1 Question'), findsOneWidget);
      expect(find.text('Deletions'), findsOneWidget);
      expect(find.text(_deletions), findsOneWidget);
      expect(find.text('Allow rm in ai-bridge'), findsOneWidget);
      expect(find.text('Give me a list'), findsOneWidget);
      expect(find.textContaining('one rm command'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
      expect(find.text('Allow once'), findsNothing);
      expect(find.text('Deny'), findsNothing);
      expect(find.textContaining('Approval'), findsNothing);
    });

    testWidgets('Send answer waits for a choice, then sends it to the Host', (
      tester,
    ) async {
      final host = FakeHostClient();
      final store = _store(host);
      store.pendingPermissions.value = [_question()];
      await _pump(tester, store);

      FilledButton send() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Send answer'),
      );
      expect(send().onPressed, isNull);

      await tester.tap(find.text('Give me a list'));
      await tester.pump();
      expect(send().onPressed, isNotNull);

      // A single choice replaces the one before it.
      await tester.tap(find.text('Allow rm in ai-bridge'));
      await tester.pump();
      await tester.tap(find.text('Give me a list'));
      await tester.pump();
      await tester.tap(find.text('Send answer'));
      await tester.pump();

      expect(host.permissionResponses, hasLength(1));
      final sent = host.permissionResponses.single;
      expect(sent.requestId, 'q1');
      expect(sent.approved, isTrue);
      expect(sent.answers, {_deletions: 'Give me a list'});
      expect(store.pendingPermissions.value, isEmpty);
      expect(find.text('Give me a list'), findsNothing);
    });

    testWidgets('Skip answers nothing', (tester) async {
      final host = FakeHostClient();
      final store = _store(host);
      store.pendingPermissions.value = [_question()];
      await _pump(tester, store);

      await tester.tap(find.text('Skip'));
      await tester.pump();

      final sent = host.permissionResponses.single;
      expect(sent.approved, isFalse);
      expect(sent.answers, isEmpty);
      expect(store.pendingPermissions.value, isEmpty);
    });

    testWidgets('several choices and an answer in the user\'s own words', (
      tester,
    ) async {
      final host = FakeHostClient();
      final store = _store(host);
      store.pendingPermissions.value = [
        _question(
          json: jsonEncode({
            'questions': [
              {
                'question': 'Which platforms?',
                'header': 'Targets',
                'multiSelect': true,
                'options': [
                  {'label': 'macOS', 'description': 'Desktop'},
                  {'label': 'iOS', 'description': 'Phone'},
                ],
              },
              {
                'question': 'Which name?',
                'options': [
                  {'label': 'Alpha', 'description': 'First'},
                ],
              },
            ],
          }),
        ),
      ];
      await _pump(tester, store);
      expect(find.text('Choose any'), findsOneWidget);

      await tester.tap(find.text('macOS'));
      await tester.tap(find.text('iOS'));
      await tester.pump();
      // The second question is still open.
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Send answer'),
            )
            .onPressed,
        isNull,
      );

      await tester.tap(find.text('Other').last);
      await tester.pump();
      await tester.enterText(
        find.descendant(
          of: find.byType(QuestionCard),
          matching: find.byType(TextField),
        ),
        'Zeta',
      );
      await tester.pump();
      // Two questions are taller than the window; scroll to the button.
      await tester.ensureVisible(find.text('Send answer'));
      await tester.pump();
      await tester.tap(find.text('Send answer'));
      await tester.pump();

      expect(host.permissionResponses.single.answers, {
        'Which platforms?': 'macOS, iOS',
        'Which name?': 'Zeta',
      });
    });
  });

  group('auto-approve', () {
    testWidgets('approves prompts but never answers a question for the user', (
      tester,
    ) async {
      final host = FakeHostClient();
      final store = _store(host);
      await store.connect();
      store.autoApproveConversations.value = {'c1'};

      host.emit(HostMethods.eventPermissionRequested, {
        'requestId': 'bash-1',
        'conversationId': 'c1',
        'toolName': 'Bash',
        'description': '{"command":"npm test"}',
      });
      host.emit(HostMethods.eventPermissionRequested, {
        'requestId': 'q-1',
        'conversationId': 'c1',
        'toolName': 'AskUserQuestion',
        'description': _questionJson,
      });
      await tester.pump(const Duration(milliseconds: 10));

      expect(
        [for (final r in host.permissionResponses) r.requestId],
        ['bash-1'],
      );
      expect(
        [for (final p in store.pendingPermissions.value) p.requestId],
        ['q-1'],
      );
    });

    test('turning auto-approve on leaves a waiting question open', () async {
      final host = FakeHostClient();
      final store = _store(host);
      store.pendingPermissions.value = [
        _question(),
        const PendingPermission(
          requestId: 'bash-1',
          conversationId: 'c1',
          toolName: 'Bash',
          description: '{"command":"npm test"}',
        ),
      ];

      await store.setAutoApprove('c1', true);

      expect(
        [for (final r in host.permissionResponses) r.requestId],
        ['bash-1'],
      );
      expect(
        [for (final p in store.pendingPermissions.value) p.requestId],
        ['q1'],
      );
    });
  });
}
