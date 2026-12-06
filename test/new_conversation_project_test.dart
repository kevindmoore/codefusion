import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';

Project _project(String id) => Project(
  id: id,
  name: id,
  rootPath: '/nonexistent/$id',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

Conversation _conv(String id, String projectId) => Conversation(
  id: id,
  projectId: projectId,
  title: id,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

/// Two projects, "codefusion" selected with its chat open; "news" has one
/// chat. Offline, so nothing talks to a Host.
WorkspaceStore _store() =>
    WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')))
      ..projects.value = [_project('codefusion'), _project('news')]
      ..conversationsByProject.value = {
        'codefusion': [_conv('cf-1', 'codefusion')],
        'news': [_conv('news-1', 'news')],
      }
      ..selectedProjectId.value = 'codefusion'
      ..selectedConversationId.value = 'cf-1';

List<String> _ids(WorkspaceStore s, String projectId) => [
  for (final c in s.conversationsByProject.value[projectId] ?? const []) c.id,
];

void main() {
  test('opening a chat in another project selects that project', () async {
    final store = _store();

    await store.openConversation('news-1');

    expect(store.selectedProjectId.value, 'news');
  });

  test('a chat created from the project list selects its project', () async {
    final store = _store();

    final conv = await store.createConversation(
      projectId: 'news',
      title: 'New Conversation',
    );

    expect(store.selectedProjectId.value, 'news');
    expect(store.selectedConversationId.value, conv.id);
  });

  test('after opening news, a new chat lands in news only', () async {
    final store = _store();
    await store.openConversation('news-1');

    // What the chat header's New Conversation button does.
    final current = store.selectedConversation.value!;
    await store.createConversation(
      projectId: current.projectId,
      title: 'New Conversation',
    );

    expect(_ids(store, 'codefusion'), ['cf-1']);
    expect(_ids(store, 'news'), hasLength(2));
  });
}
