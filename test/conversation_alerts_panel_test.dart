import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/conversation/permission_summary.dart';
import 'package:codefusion/features/home/state/workspace_agent_events.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('PermissionSummary extracts top-level Claude tool input JSON', () {
    final bash = PermissionSummary.fromPermission(
      'Bash',
      '{"command":"npm run build","description":"Build bundle"}',
    );
    expect(bash.title, 'Run shell command');
    expect(bash.detail, 'npm run build');

    final edit = PermissionSummary.fromPermission(
      'Write',
      '{"file_path":"/tmp/app/config.yaml"}',
    );
    expect(edit.title, 'Modify files');
    expect(edit.detail, '/tmp/app/config.yaml');
  });

  testWidgets(
    'Bottom ConversationAlertsPanel surfaces errors and Deny/Allow Once/Allow Always permissions',
    (tester) async {
      final store = WorkspaceStore(
        HostClient(Uri.parse('ws://127.0.0.1:1/ws')),
      );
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
            title: 'Test Conv',
            provider: ProviderKind.claudeCode,
            createdAt: now,
            updatedAt: now,
          ),
        ],
      };
      store.selectedConversationId.value = 'c1';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ConversationPanel(store: store, onReviewChanges: () {}),
          ),
        ),
      );

      // Initially hidden when there are no errors or permissions.
      expect(find.text('Clear errors'), findsNothing);

      // Surface an execution error in the bottom panel.
      store.handleAgentError({
        'id': 'err-1',
        'conversationId': 'c1',
        'title': 'Tool error: Bash',
        'message': 'Permission denied for Bash(npm test)',
      });
      await tester.pump();

      expect(find.text('1 Error'), findsOneWidget);
      expect(find.text('Tool error: Bash'), findsOneWidget);
      expect(find.text('Permission denied for Bash(npm test)'), findsOneWidget);

      // Add a pending permission alongside the error.
      store.pendingPermissions.value = [
        const PendingPermission(
          requestId: 'req-1',
          conversationId: 'c1',
          toolName: 'Bash',
          description: '{"command":"npm test"}',
        ),
      ];
      await tester.pump();

      expect(find.text('1 Approval Needed · 1 Error'), findsOneWidget);
      expect(find.text('Deny'), findsOneWidget);
      expect(find.text('Allow Once'), findsOneWidget);
      expect(find.text('Allow Always'), findsOneWidget);

      // Test Deny clears the permission.
      await tester.tap(find.text('Deny'));
      await tester.pump();
      expect(store.pendingPermissions.value, isEmpty);
      expect(find.text('1 Error'), findsOneWidget);

      // Test Allow Once clears the permission without enabling auto-approve.
      store.pendingPermissions.value = [
        const PendingPermission(
          requestId: 'req-2',
          conversationId: 'c1',
          toolName: 'Bash',
          description: '{"command":"npm run lint"}',
        ),
      ];
      await tester.pump();
      await tester.tap(find.text('Allow Once'));
      await tester.pump();
      expect(store.pendingPermissions.value, isEmpty);
      expect(store.autoApproveConversations.value.contains('c1'), isFalse);

      // Test Allow Always enables auto-approve for the conversation.
      store.pendingPermissions.value = [
        const PendingPermission(
          requestId: 'req-3',
          conversationId: 'c1',
          toolName: 'Bash',
          description: '{"command":"npm run build"}',
        ),
      ];
      await tester.pump();
      await tester.tap(find.text('Allow Always'));
      await tester.pump();
      expect(store.pendingPermissions.value, isEmpty);
      expect(store.autoApproveConversations.value.contains('c1'), isTrue);

      // Test Clear errors removes all errors and hides the panel.
      await tester.tap(find.text('Clear errors'));
      await tester.pump();
      expect(store.errorsByConversation.value['c1'], isNull);
      expect(find.text('1 Error'), findsNothing);
    },
  );
}
