import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/home/state/workspace_sync_events.dart';
import 'package:codefusion/features/projects/projects_panel.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_host_client.dart';

Project _project(String id, {bool later = false}) => Project(
  id: id,
  name: id,
  rootPath: '/tmp/$id',
  isLater: later,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

Conversation _chat(String id, String projectId) => Conversation(
  id: id,
  projectId: projectId,
  title: id,
  provider: ProviderKind.claudeCode,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

/// Offline, with two projects on each tab and two chats in each project.
WorkspaceStore _store() {
  final store = WorkspaceStore(FakeHostClient(connected: false));
  store.projects.value = [
    _project('a1'),
    _project('a2'),
    _project('l1', later: true),
    _project('l2', later: true),
  ];
  store.conversationsByProject.value = {
    for (final p in store.projects.value)
      p.id: [_chat('${p.id}-x', p.id), _chat('${p.id}-y', p.id)],
  };
  return store;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  void expectOpen(WorkspaceStore store, String project, String chat) {
    expect(store.selectedProjectId.value, project);
    expect(store.selectedConversationId.value, chat);
  }

  test('each tab goes back to its own project and conversation', () async {
    final store = _store();
    await store.openConversation('a2-y');
    // Nothing opened on Later yet: the conversation stays.
    await store.showProjectTab(ProjectTab.later);
    expectOpen(store, 'a2', 'a2-y');

    await store.openConversation('l2-y');
    await store.showProjectTab(ProjectTab.active);
    expectOpen(store, 'a2', 'a2-y');
    await store.showProjectTab(ProjectTab.later);
    expectOpen(store, 'l2', 'l2-y');
  });

  test('it is remembered across a restart', () async {
    final before = _store();
    await before.openConversation('a2-y');
    await before.showProjectTab(ProjectTab.later);
    await before.openConversation('l1-x');
    await pumpEventQueue();

    final after = _store()..projectTab.value = ProjectTab.later;
    await after.selectProject('l1');
    await after.showProjectTab(ProjectTab.active);
    expectOpen(after, 'a2', 'a2-y');
  });

  test('a project moved or removed since is not opened', () async {
    for (final gone in [true, false]) {
      final store = _store();
      await store.openConversation('a2-y');
      await store.showProjectTab(ProjectTab.later);
      await store.openConversation('l1-x');
      store.projects.value = [
        for (final p in store.projects.value)
          if (p.id != 'a2') p else if (!gone) p.copyWith(isLater: true),
      ];
      await store.showProjectTab(ProjectTab.active);
      expect(store.projectTab.value, ProjectTab.active);
      expectOpen(store, 'l1', 'l1-x');
    }
  });

  test('a conversation deleted since opens the first one left', () async {
    final store = _store();
    await store.openConversation('a2-y');
    await store.showProjectTab(ProjectTab.later);
    await store.openConversation('l1-x');
    store.removeConversation('a2-y');
    await store.showProjectTab(ProjectTab.active);
    expectOpen(store, 'a2', 'a2-x');
  });

  test('switching twice quickly ends on the tab showing', () async {
    final store = _store();
    await store.openConversation('a2-y');
    await store.showProjectTab(ProjectTab.later);
    await store.openConversation('l2-y');
    final first = store.showProjectTab(ProjectTab.active);
    final second = store.showProjectTab(ProjectTab.later);
    await Future.wait([first, second]);
    expect(store.projectTab.value, ProjectTab.later);
    expectOpen(store, 'l2', 'l2-y');
  });

  testWidgets('clicking the tabs selects it in the list', (tester) async {
    final store = _store();
    await store.openConversation('a2-y');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProjectsPanel(store: store)),
      ),
    );
    await tester.tap(find.text('Later (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('l2-y'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active (2)'));
    await tester.pumpAndSettle();
    expectOpen(store, 'a2', 'a2-y');
    final row = tester.widget<ListTile>(
      find.ancestor(of: find.text('a2-y'), matching: find.byType(ListTile)),
    );
    expect(row.selected, isTrue);
  });
}
