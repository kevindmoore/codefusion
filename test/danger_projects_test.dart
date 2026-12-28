import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_host_client.dart';

void main() {
  test('danger mode is back after the app restarts', () async {
    final host = FakeHostClient()..dangerIds = {};
    await WorkspaceStore(host).setDangerMode('p1', true);
    expect(host.dangerIds, {'p1'});

    final restarted = WorkspaceStore(host);
    await restarted.syncPendingPermissions();
    expect(restarted.dangerProjects.ids.value, {'p1'});
  });

  test('a change on another device shows here', () async {
    final host = FakeHostClient()..dangerIds = {};
    final store = WorkspaceStore(host);
    await store.connect();
    for (final enabled in [true, false]) {
      host.emit(HostMethods.eventPermissionDangerChanged, {
        'projectId': 'p1',
        'enabled': enabled,
      });
      await Future<void>.delayed(Duration.zero);
      expect(store.dangerProjects.ids.value.contains('p1'), enabled);
    }
  });

  test('turning it off while the Host is away sticks', () async {
    final host = FakeHostClient()..dangerIds = {'p1'};
    final store = WorkspaceStore(host);
    await store.syncPendingPermissions();
    host.connected = false;
    await store.setDangerMode('p1', false);
    expect(host.dangerIds, {'p1'});

    host.connected = true;
    await store.syncPendingPermissions();
    expect(host.dangerIds, isEmpty);
    expect(store.dangerProjects.ids.value, isEmpty);
  });

  test('an older Host without the list keeps the choice made here', () async {
    final store = WorkspaceStore(FakeHostClient());
    await store.setDangerMode('p1', true);
    await store.syncPendingPermissions();
    expect(store.dangerProjects.ids.value, {'p1'});
  });
}
