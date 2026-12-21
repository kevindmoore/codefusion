import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

WorkspaceStore _store() {
  final store = WorkspaceStore(FakeHostClient());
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
  store.messagesByConversation.value = {
    'c1': const [
      ChatEntry(
        id: 'a1',
        role: 'assistant',
        text:
            'Alpha paragraph one.\n\n- Bravo list item\n\n'
            '```bash\nflutter test\n```',
      ),
      ChatEntry(
        id: 'a2',
        role: 'assistant',
        text: 'Charlie in the next reply.',
      ),
    ],
  };
  return store;
}

void main() {
  testWidgets(
    'a drag selects across paragraphs, lists, code and replies, and ⌘C '
    'copies it without the \$ prompt',
    (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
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
      tester.view.physicalSize = const Size(1000, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ConversationPanel(store: _store(), onReviewChanges: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final start = tester.getTopLeft(find.textContaining('Alpha'));
      final end = tester.getBottomRight(find.textContaining('Charlie'));
      final gesture = await tester.startGesture(
        start + const Offset(1, 2),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveTo(end - const Offset(1, 2));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();

      expect(copied, isNotNull);
      expect(copied, contains('Alpha paragraph one.'));
      expect(copied, contains('Bravo list item'));
      expect(copied, contains('flutter test'));
      expect(copied, contains('Charlie in the next reply'));
      expect(copied, isNot(contains(r'$')));
      // Paragraphs, list items, code and replies stay on separate lines.
      expect(
        copied,
        startsWith(
          'Alpha paragraph one.\n• Bravo list item\nflutter test\nCharlie',
        ),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
