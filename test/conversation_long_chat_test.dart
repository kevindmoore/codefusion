import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/conversation/message_bubble.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

/// Opening a long chat must lay out only the newest messages. Scrolling a
/// lazy list to its end lays out every message on the way, which froze the
/// app for seconds when switching to a project with a large conversation.
void main() {
  testWidgets('a long chat opens at the newest message without building '
      'the oldest', (tester) async {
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
          title: 'Long Chat',
          createdAt: now,
          updatedAt: now,
        ),
      ],
    };
    store.selectedConversationId.value = 'c1';
    store.messagesByConversation.value = {
      'c1': [
        for (var i = 0; i < 2000; i++)
          ChatEntry(
            id: 'm-$i',
            role: i.isEven ? 'user' : 'assistant',
            text: 'Message line $i\nwith a second line.',
          ),
      ],
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 600,
            child: ConversationPanel(store: store, onReviewChanges: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Message line 1999'), findsOneWidget);
    // Only the on-screen messages (plus the scroll cache) are built.
    expect(
      find.byType(MessageBubble, skipOffstage: false).evaluate().length,
      lessThan(100),
    );

    // A new message keeps the view at the bottom.
    store.messagesByConversation.value = {
      'c1': [
        ...store.messagesByConversation.value['c1']!,
        const ChatEntry(id: 'm-new', role: 'assistant', text: 'Newest reply'),
      ],
    };
    await tester.pumpAndSettle();
    expect(find.text('Newest reply'), findsOneWidget);
  });
}
