import 'package:codefusion/features/home/presentation/compact_app_bar_title.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'support/fake_host_client.dart';

WorkspaceStore _store() {
  final store = WorkspaceStore(FakeHostClient());
  final now = DateTime.now().toUtc();
  store.projects.value = [
    Project(
      id: 'p1',
      name: 'Demo App',
      rootPath: '/tmp/demo',
      createdAt: now,
      updatedAt: now,
    ),
  ];
  store.selectedProjectId.value = 'p1';
  Conversation conv(String id, String title) => Conversation(
    id: id,
    projectId: 'p1',
    title: title,
    provider: ProviderKind.claudeCode,
    model: 'sonnet',
    effort: 'medium',
    createdAt: now,
    updatedAt: now,
  );
  store.conversationsByProject.value = {
    'p1': [conv('c1', 'Fix login bug'), conv('c2', 'Add dark mode')],
  };
  store.selectedConversationId.value = 'c1';
  return store;
}

void main() {
  testWidgets('the phone top bar names the open chat and its project on the '
      'Chat tab, and follows a chat switch', (tester) async {
    final store = _store();
    final panel = signal<String>('conversation');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            title: CompactAppBarTitle(store: store, activePanelId: panel),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('compact-chat-title')), findsOneWidget);
    expect(find.text('Fix login bug'), findsOneWidget);
    expect(find.text('Demo App'), findsOneWidget);

    store.selectedConversationId.value = 'c2';
    await tester.pump();
    expect(find.text('Add dark mode'), findsOneWidget);
    expect(find.text('Fix login bug'), findsNothing);

    // Other tabs, or no chat open, show the app name.
    panel.value = 'projects';
    await tester.pump();
    expect(find.byKey(const Key('compact-chat-title')), findsNothing);
    expect(find.text('Add dark mode'), findsNothing);

    panel.value = 'conversation';
    store.selectedConversationId.value = null;
    await tester.pump();
    expect(find.byKey(const Key('compact-chat-title')), findsNothing);
  });
}
