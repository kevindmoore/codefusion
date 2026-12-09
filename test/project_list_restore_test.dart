import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_host_client.dart';

Project _project(String id, {bool collapsed = false}) => Project(
  id: id,
  name: id,
  rootPath: '/tmp/$id',
  isCollapsed: collapsed,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

Conversation _conv(String id, String projectId) => Conversation(
  id: id,
  projectId: projectId,
  title: 'Chat $id',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

FakeHostClient _host() => FakeHostClient()
  ..projectList = [
    _project('alpha'),
    _project('beta'),
    _project('gamma', collapsed: true),
  ]
  ..conversations = {
    'alpha': [_conv('a1', 'alpha')],
    'beta': [_conv('b1', 'beta'), _conv('b2', 'beta')],
    'gamma': [_conv('g1', 'gamma')],
  };

void main() {
  test('after a restart every expanded project shows its chats', () async {
    final host = _host();
    final store = WorkspaceStore(host);

    await store.refreshProjects();

    expect(store.selectedProjectId.value, 'alpha');
    expect(
      [for (final c in store.visibleConversationsFor('alpha')) c.id],
      ['a1'],
    );
    expect(
      [for (final c in store.visibleConversationsFor('beta')) c.id],
      ['b1', 'b2'],
    );
    // A collapsed project shows no chats, so they are not fetched yet.
    expect(store.conversationsByProject.value.containsKey('gamma'), isFalse);
    expect(host.conversationRequests, isNot(contains('gamma')));
    // The selected project's chats are not fetched twice.
    expect(
      host.conversationRequests.where((id) => id == 'alpha'),
      hasLength(1),
    );
  });

  test('expanding a project loads its chats and is remembered', () async {
    final host = _host();
    final store = WorkspaceStore(host);
    await store.refreshProjects();

    await store.toggleProjectCollapsed('gamma');

    expect(
      [for (final c in store.visibleConversationsFor('gamma')) c.id],
      ['g1'],
    );
    expect(host.updatedProjects.single.id, 'gamma');
    expect(host.updatedProjects.single.isCollapsed, isFalse);

    // Next launch: the Host lists gamma as expanded, so its chats load.
    final restarted = WorkspaceStore(host);
    await restarted.refreshProjects();
    expect(restarted.conversationsByProject.value.keys, containsAll(['gamma']));
  });

  test('collapsing and favoriting are saved on the Host', () async {
    final host = _host();
    final store = WorkspaceStore(host);
    await store.refreshProjects();

    await store.toggleProjectCollapsed('beta');
    await store.toggleProjectFavorite('alpha');

    expect(
      [for (final p in host.updatedProjects) (p.id, p.isCollapsed)],
      [('beta', true), ('alpha', false)],
    );
    expect(host.updatedProjects.last.isFavorite, isTrue);
    expect(
      store.projects.value.firstWhere((p) => p.id == 'beta').isCollapsed,
      isTrue,
    );
  });

  test('one project that fails to load does not hide the others', () async {
    final host = _FailingHost()
      ..projectList = [_project('alpha'), _project('bad'), _project('beta')]
      ..conversations = {
        'alpha': [_conv('a1', 'alpha')],
        'beta': [_conv('b1', 'beta')],
      };
    final store = WorkspaceStore(host);

    await store.refreshProjects();

    expect(
      store.conversationsByProject.value.keys,
      containsAll(['alpha', 'beta']),
    );
    expect(store.conversationsByProject.value.containsKey('bad'), isFalse);
  });
}

class _FailingHost extends FakeHostClient {
  @override
  Future<List<Conversation>> listConversations(String projectId) async {
    if (projectId == 'bad') throw StateError('unreadable');
    return super.listConversations(projectId);
  }
}
