import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

WorkspaceStore _store({String? sessionId}) {
  // Connected: offline, a retry would wait in the queue instead.
  final store = WorkspaceStore(FakeHostClient());
  final now = DateTime.now().toUtc();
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
        title: 'Errors',
        nativeSessionId: sessionId,
        status: ConversationStatus.failed,
        createdAt: now,
        updatedAt: now,
      ),
    ],
  };
  store.selectedConversationId.value = 'c1';
  store.messagesByConversation.value = {
    'c1': const [ChatEntry(id: 'u1', role: 'user', text: 'fix the build')],
  };
  return store;
}

void _toolError(WorkspaceStore s, String id) => s.handleAgentError({
  'id': id,
  'conversationId': 'c1',
  'title': 'Tool error: Bash',
  'message': 'exit code 1',
  'kind': 'tool',
  'toolName': 'Bash',
});

void main() {
  test('tool errors the agent worked past clear when the turn completes', () {
    final s = _store();
    _toolError(s, 'e1');
    _toolError(s, 'e2');
    s.handleAgentError({
      'id': 'e3',
      'conversationId': 'c1',
      'title': 'Agent turn failed',
      'message': 'boom',
      'kind': 'turn',
    });
    expect(s.errorsByConversation.value['c1'], hasLength(3));

    s.handleAgentDelta({
      'conversationId': 'c1',
      'status': 'completed',
      'text': '',
      'done': true,
    });
    final left = s.errorsByConversation.value['c1']!;
    expect(left.single.kind, ConversationErrorKind.turn);
  });

  test('tool errors stay while the turn is still running or after failure', () {
    final s = _store();
    _toolError(s, 'e1');
    s.handleAgentDelta({
      'conversationId': 'c1',
      'status': 'failed',
      'text': 'Error: x',
      'done': true,
    });
    expect(s.errorsByConversation.value['c1'], hasLength(1));
  });

  test('errors from an older Host are classified by tool name', () {
    final s = _store();
    s.handleAgentError({
      'id': 'old',
      'conversationId': 'c1',
      'title': 'Tool error: Read',
      'message': 'not found',
      'toolName': 'Read',
    });
    expect(
      s.errorsByConversation.value['c1']!.single.kind,
      ConversationErrorKind.tool,
    );
  });

  testWidgets('Retry resends the last message and removes the error', (
    tester,
  ) async {
    final s = _store(sessionId: 'old-session');
    s.handleAgentError({
      'id': 'e1',
      'conversationId': 'c1',
      'title': 'Agent turn failed',
      'message': 'No conversation found with session ID: old-session',
      'kind': 'turn',
    });
    _toolError(s, 'e2');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationPanel(store: s, onReviewChanges: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Only the failed turn offers Retry; Claude lost the session, so the
    // retry starts a new one.
    expect(find.text('Retry in new session'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    await tester.tap(find.text('Retry in new session'));
    // The resent turn runs, so its spinner never settles.
    await tester.pump();
    await tester.pump();

    final users = s.messagesByConversation.value['c1']!
        .where((e) => e.role == 'user')
        .map((e) => e.text);
    expect(users, ['fix the build', 'fix the build']);
    final errors = s.errorsByConversation.value['c1']!;
    expect(errors.single.kind, ConversationErrorKind.tool);
    expect(
      s.conversationsByProject.value['p1']!.single.nativeSessionId,
      isNull,
    );
  });
}
