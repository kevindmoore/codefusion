import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The project and conversation last open on a tab.
typedef TabSelection = ({String projectId, String? conversationId});

/// Remembers what was open on each Projects tab, across restarts too.
class TabSelections {
  final _selections = <ProjectTab, TabSelection>{};

  static String preference(ProjectTab tab) => 'tabSelection.${tab.name}';

  void remember(ProjectTab tab, TabSelection selection) {
    final before = _selections[tab];
    // The project's chats may still be loading; keep the one known.
    final next =
        selection.conversationId == null &&
            before?.projectId == selection.projectId
        ? before!
        : selection;
    _selections[tab] = next;
    _save(tab, next);
  }

  Future<TabSelection?> recall(ProjectTab tab) async {
    final known = _selections[tab];
    if (known != null) return known;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(preference(tab));
      if (saved == null || saved.isEmpty) return null;
      return (
        projectId: saved.first,
        conversationId: saved.length > 1 ? saved[1] : null,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> _save(ProjectTab tab, TabSelection selection) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(preference(tab), [
        selection.projectId,
        ?selection.conversationId,
      ]);
    } catch (_) {}
  }
}

/// Switching between the Active and Later tabs.
extension WorkspaceTabActions on WorkspaceStore {
  static ProjectTab _tabOf(Project p) =>
      p.isLater ? ProjectTab.later : ProjectTab.active;

  /// Shows [tab] and opens what was last open there. What is open now is
  /// remembered for its own tab. With nothing to go back to, the current
  /// conversation stays open.
  Future<void> showProjectTab(ProjectTab tab) async {
    final open = selectedProject.value;
    if (open != null) {
      tabSelections.remember(_tabOf(open), (
        projectId: open.id,
        conversationId: selectedConversation.value?.id,
      ));
    }
    projectTab.value = tab;
    if (open != null && _tabOf(open) == tab) return;

    final last = await tabSelections.recall(tab);
    // The user may have moved on while it loaded.
    if (last == null ||
        projectTab.value != tab ||
        selectedProjectId.value != open?.id) {
      return;
    }
    // It may have been removed, archived or moved to the other tab since.
    final stillThere = projects.value.any(
      (p) => p.id == last.projectId && !p.isArchived && _tabOf(p) == tab,
    );
    if (stillThere) {
      await selectProject(last.projectId, conversationId: last.conversationId);
    }
  }
}
