import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_host_client.dart';

Map<String, Object?> _prompt(String id, {String tool = 'Bash'}) => {
  'requestId': id,
  'conversationId': 'c1',
  'toolName': tool,
  'description': '{"command":"flutter test"}',
};

void _inDanger(WorkspaceStore store) {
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
  store.dangerProjects.ids.value = {'p1'};
}

void main() {
  test('a prompt sent before the app connected shows on connect', () async {
    final host = FakeHostClient(connected: false)
      ..openPermissions = [_prompt('r1')];
    final store = WorkspaceStore(host);
    await store.connect();
    expect(store.pendingPermissions.value.map((p) => p.requestId), ['r1']);
  });

  test('prompts answered elsewhere while away are dropped', () async {
    final host = FakeHostClient()..openPermissions = [_prompt('r2')];
    final store = WorkspaceStore(host);
    store.pendingPermissions.value = [
      PendingPermission.fromPayload(_prompt('r1')),
      PendingPermission.fromPayload(_prompt('r2')),
    ];
    await store.syncPendingPermissions();
    expect(store.pendingPermissions.value.map((p) => p.requestId), ['r2']);
  });

  test('a prompt already shown is not added twice', () async {
    final host = FakeHostClient()..openPermissions = [_prompt('r1')];
    final store = WorkspaceStore(host);
    store.handlePermissionRequested(_prompt('r1'));
    await store.syncPendingPermissions();
    expect(store.pendingPermissions.value, hasLength(1));
  });

  test('auto-approve still answers a caught-up prompt', () async {
    final host = FakeHostClient()..openPermissions = [_prompt('r1')];
    final store = WorkspaceStore(host);
    _inDanger(store);
    await store.syncPendingPermissions();
    expect(store.pendingPermissions.value, isEmpty);
  });

  test('an agent question is never auto-answered', () async {
    final host = FakeHostClient()
      ..openPermissions = [_prompt('q1', tool: PendingPermission.questionTool)];
    final store = WorkspaceStore(host);
    _inDanger(store);
    await store.syncPendingPermissions();
    expect(store.pendingPermissions.value.map((p) => p.requestId), ['q1']);
  });
}
