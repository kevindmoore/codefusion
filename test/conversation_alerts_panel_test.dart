import 'package:codefusion/features/conversation/code_block_bubble.dart';
import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/conversation/message_bubble.dart';
import 'package:flutter/services.dart';
import 'package:codefusion/features/conversation/permission_summary.dart';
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

      // Surface an execution error with toolInput in the bottom panel.
      store.handleAgentError({
        'id': 'err-1',
        'conversationId': 'c1',
        'title': 'Permission denied: Bash',
        'toolName': 'Bash',
        'toolInput': '{"command":"python3 -c \\"print(1)\\""}',
        'message': 'Command blocked by userSettings deny rule',
      });
      await tester.pump();

      expect(find.text('1 Error'), findsOneWidget);
      expect(find.text('Permission denied: Bash'), findsOneWidget);
      expect(find.text('python3 -c "print(1)"'), findsOneWidget);
      expect(
        find.text('Command blocked by userSettings deny rule'),
        findsOneWidget,
      );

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
      expect(find.text('Allow once'), findsOneWidget);
      expect(find.text('Allow for this chat'), findsOneWidget);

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
      await tester.tap(find.text('Allow once'));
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
      await tester.tap(find.text('Allow for this chat'));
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

  testWidgets(
    'ConversationPanel shows scroll-to-top and scroll-to-bottom buttons when scrollable',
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
            title: 'Long Chat',
            provider: ProviderKind.claudeCode,
            createdAt: now,
            updatedAt: now,
          ),
        ],
      };
      store.selectedConversationId.value = 'c1';
      store.messagesByConversation.value = {
        'c1': [
          for (var i = 0; i < 30; i++)
            ChatEntry(
              id: 'm-$i',
              role: i.isEven ? 'user' : 'assistant',
              text: 'Message line $i\nwith extra content to force scrolling.',
            ),
        ],
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 500,
              child: ConversationPanel(store: store, onReviewChanges: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Scroll to top'), findsOneWidget);
      expect(find.byTooltip('Scroll to bottom'), findsOneWidget);

      // Starts scrolled to bottom; tapping Scroll to top reveals message 0.
      await tester.tap(find.byTooltip('Scroll to top'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Message line 0'), findsOneWidget);

      // Tapping Scroll to bottom returns to the last message.
      await tester.tap(find.byTooltip('Scroll to bottom'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Message line 29'), findsOneWidget);
    },
  );

  testWidgets('User MessageBubble spans full width and formats markdown text', (
    tester,
  ) async {
    const entry = ChatEntry(
      id: 'u1',
      role: 'user',
      text: '# My Request\n\nPlease update **main.dart** and run `flutter test`:\n- Check layout\n- Verify formatting',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            child: MessageBubble(entry: entry, onOpenFileLink: (_, _) {}),
          ),
        ),
      ),
    );

    final size = tester.getSize(find.byType(MessageBubble));
    expect(size.width, 800);
    expect(find.text('You'), findsOneWidget);
    expect(find.byTooltip('Copy message'), findsNothing);
    expect(find.byTooltip('Copy reply'), findsNothing);
    expect(
      find.textContaining('My Request', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('Check layout', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('assistant replies can be copied and shell blocks run', (
    tester,
  ) async {
    const entry = ChatEntry(
      id: 'a1',
      role: 'assistant',
      text: 'Try this:\n```bash\nflutter test\n```\nand\n```dart\nvar a = 1;\n```',
    );
    final ran = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MessageBubble(
              entry: entry,
              onOpenFileLink: (_, _) {},
              onRunCommand: ran.add,
            ),
          ),
        ),
      ),
    );

    expect(find.byTooltip('Copy reply'), findsOneWidget);
    expect(find.byTooltip('Copy Code'), findsNWidgets(2));
    // Only the shell block gets Run.
    expect(find.byTooltip('Run in Terminal'), findsOneWidget);
    await tester.tap(find.byTooltip('Run in Terminal'));
    expect(ran, ['flutter test\n']);

    // Reply copy sits in the top right corner, not under the text.
    final bubble = tester.getRect(find.byType(MessageBubble));
    final copy = tester.getRect(find.byTooltip('Copy reply'));
    expect(copy.right, closeTo(bubble.right, 12));
    expect(copy.top, lessThan(bubble.top + 24));

    // The shell command shows as a "$ command" bubble.
    expect(find.text(r'$'), findsOneWidget);
  });

  testWidgets('copy buttons confirm with a check mark', (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CodeBlockBubble(lang: 'bash', code: 'npm run dev\n'),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Copy Code'));
    await tester.pump();
    expect(copied, ['npm run dev']);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.byTooltip('Run in Terminal'), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    expect(find.byIcon(Icons.check), findsNothing);
  });

  testWidgets('recoverable tool errors start collapsed as quiet Tool Notices', (
    tester,
  ) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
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

    store.handleAgentError({
      'id': 'tool-err-1',
      'conversationId': 'c1',
      'title': 'Tool error: Bash',
      'toolName': 'Bash',
      'toolInput': '{"command":"grep foo bar"}',
      'message': 'Exit code 1',
      'kind': 'tool',
    });
    await tester.pump();

    expect(find.text('1 Tool Notice'), findsOneWidget);
    // Collapsed by default so transient tool exits don't hijack the screen.
    expect(find.text('Exit code 1'), findsNothing);

    // Tapping the header expands the quiet notice card.
    await tester.tap(find.text('1 Tool Notice'));
    await tester.pump();
    expect(find.text('Exit code 1'), findsOneWidget);
  });
}
