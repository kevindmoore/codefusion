import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';

/// How projects show in the project list. Saved on the Host, so the list
/// looks the same after a restart.
extension WorkspaceProjectActions on WorkspaceStore {
  /// Expands or collapses [projectId]. Expanding loads its chats if they are
  /// not loaded yet.
  Future<void> toggleProjectCollapsed(String projectId) async {
    final project = _project(projectId);
    if (project == null) return;
    await _save(project.copyWith(isCollapsed: !project.isCollapsed));
    await loadExpandedConversations();
  }

  Future<void> toggleProjectFavorite(String projectId) async {
    final project = _project(projectId);
    if (project == null) return;
    await _save(project.copyWith(isFavorite: !project.isFavorite));
  }

  Project? _project(String projectId) {
    for (final p in projects.value) {
      if (p.id == projectId) return p;
    }
    return null;
  }

  /// Shows [project] at once, then saves it on the Host. A failed save keeps
  /// the change on screen; it is only lost when the app restarts.
  Future<void> _save(Project project) async {
    projects.value = [
      for (final p in projects.value)
        if (p.id == project.id) project else p,
    ];
    if (!client.isConnected) return;
    try {
      await client.updateProject(project);
    } catch (_) {}
  }
}
