import 'package:codefusion/features/home/presentation/workspace_panel_registry.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'Clicking a project or conversation focuses the AI Conversation view',
    (tester) async {
      final store = WorkspaceStore(
        HostClient(Uri.parse('ws://127.0.0.1:1/ws')),
      );
      final now = DateTime.now().toUtc();
      store.projects.value = [
        Project(
          id: 'p1',
          name: 'Alpha App',
          rootPath: '/tmp/alpha',
          createdAt: now,
          updatedAt: now,
        ),
        Project(
          id: 'p2',
          name: 'Beta App',
          rootPath: '/tmp/beta',
          createdAt: now,
          updatedAt: now,
        ),
      ];
      store.conversationsByProject.value = {
        'p1': [
          Conversation(
            id: 'c1',
            projectId: 'p1',
            title: 'Alpha Chat',
            provider: ProviderKind.claudeCode,
            createdAt: now,
            updatedAt: now,
          ),
        ],
        'p2': [
          Conversation(
            id: 'c2',
            projectId: 'p2',
            title: 'Beta Chat',
            provider: ProviderKind.claudeCode,
            createdAt: now,
            updatedAt: now,
          ),
        ],
      };
      store.selectedProjectId.value = 'p1';
      store.selectedConversationId.value = 'c1';

      final focusedPanels = <String>[];
      final registry = buildWorkspacePanelRegistry(
        store: store,
        focusPanel: focusedPanels.add,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Builder(builder: registry['projects']!.builder)),
        ),
      );

      // Clicking a project selects it and focuses the AI Conversation panel.
      await tester.tap(find.text('Beta App'));
      await tester.pump();
      expect(store.selectedProjectId.value, 'p2');
      expect(store.selectedConversationId.value, 'c2');
      expect(focusedPanels, ['conversation']);

      // Clicking a conversation under another project switches project + chat and focuses conversation.
      await tester.tap(find.text('Alpha Chat'));
      await tester.pump();
      expect(store.selectedProjectId.value, 'p1');
      expect(store.selectedConversationId.value, 'c1');
      expect(focusedPanels, ['conversation', 'conversation']);
    },
  );
}
