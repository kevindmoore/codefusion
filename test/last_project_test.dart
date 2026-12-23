import 'package:codefusion/features/home/state/last_project.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_host_client.dart';

Project _project(String id, {bool later = false, bool archived = false}) =>
    Project(
      id: id,
      name: id,
      rootPath: '/tmp/$id',
      isLater: later,
      isArchived: archived,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

final _active = _project('active');
final _other = _project('other');
final _later = _project('later', later: true);
final _archived = _project('archived', archived: true);

/// A store as at startup: nothing selected yet. Offline, so selecting a
/// project doesn't load its panels.
WorkspaceStore _startingStore() {
  final client = FakeHostClient(connected: false)
    ..projectList = [_active, _other, _later, _archived];
  return WorkspaceStore(client);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('choosing a project saves it, and a restart opens it again', () async {
    final before = _startingStore();
    await before.refreshProjects();
    expect(before.selectedProjectId.value, 'active');

    await before.selectProject('other');
    await pumpEventQueue();

    final after = _startingStore();
    await after.refreshProjects();
    expect(after.selectedProjectId.value, 'other');
  });

  test('a Later project worked on last opens on the Later tab', () async {
    SharedPreferences.setMockInitialValues({LastProject.preference: 'later'});
    final store = _startingStore();
    await store.refreshProjects();
    expect(store.selectedProjectId.value, 'later');
    expect(store.projectTab.value, ProjectTab.later);
  });

  test('a saved project that is gone or archived falls back to the top of '
      'the Active tab', () async {
    for (final saved in ['deleted', 'archived']) {
      SharedPreferences.setMockInitialValues({LastProject.preference: saved});
      final store = _startingStore()..projectTab.value = ProjectTab.later;
      await store.refreshProjects();
      expect(store.selectedProjectId.value, 'active', reason: saved);
      expect(store.projectTab.value, ProjectTab.active, reason: saved);
    }
  });

  test('refreshing the list keeps the current project', () async {
    SharedPreferences.setMockInitialValues({LastProject.preference: 'other'});
    final store = _startingStore();
    await store.refreshProjects();
    await store.selectProject('later');
    await store.refreshProjects();
    expect(store.selectedProjectId.value, 'later');
  });
}
