import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/hover_reveal.dart';
import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/projects/add_project_dialog.dart';
import 'package:codefusion/features/projects/rename_title_dialog.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

export 'add_project_dialog.dart';

class ProjectsPanel extends StatelessWidget {
  const ProjectsPanel({
    super.key,
    required this.store,
    this.pickDirectory,
    this.onOpenConversation,
  });

  final WorkspaceStore store;
  final Future<String?> Function()? pickDirectory;
  final VoidCallback? onOpenConversation;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search projects...',
                    isDense: true,
                    prefixIcon: Icon(Icons.search, size: 16),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => store.projectSearchQuery.value = v,
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Add Project',
                icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                onPressed: () => showAddProjectDialog(
                  context,
                  store,
                  pickDirectory: pickDirectory,
                ),
              ),
              SignalBuilder(
                builder: (context) {
                  final showArchived = store.showArchivedConversations.value;
                  return IconButton(
                    tooltip: showArchived ? 'Hide Archived' : 'Show Archived',
                    isSelected: showArchived,
                    icon: const Icon(Icons.inventory_2_outlined, size: 18),
                    selectedIcon: const Icon(Icons.inventory_2, size: 18),
                    onPressed: () =>
                        store.showArchivedConversations.value = !showArchived,
                  );
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: SignalBuilder(
            builder: (context) {
              final projectList = store.filteredProjects.value;
              store.conversationsByProject.value;
              store.showArchivedConversations.value;
              store.providerFilter.value;

              Future<void> refresh() async {
                if (!store.client.isConnected) return;
                await store.refreshProjects();
              }

              if (projectList.isEmpty) {
                return RefreshIndicator(
                  onRefresh: refresh,
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: SizedBox(
                        height: constraints.maxHeight,
                        child: const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('No projects match.'),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    for (final project in projectList) ...[
                      HoverReveal.row(
                        selected: store.selectedProjectId.value == project.id,
                        builder: (context, revealed) => ListTile(
                          dense: true,
                          leading: IconButton(
                            icon: Icon(
                              project.isCollapsed
                                  ? Icons.chevron_right
                                  : Icons.expand_more,
                              size: 18,
                            ),
                            onPressed: () =>
                                store.toggleProjectCollapsed(project.id),
                          ),
                          title: Row(
                            children: [
                              if (project.isFavorite)
                                Padding(
                                  padding: const EdgeInsets.only(right: 4),
                                  child: Icon(
                                    Icons.star,
                                    size: 14,
                                    color: context.cfColors.modified,
                                  ),
                                ),
                              Expanded(
                                child: Text(
                                  project.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            project.rootPath,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: HoverReveal.actions(
                            revealed: revealed,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'New Conversation',
                                  icon: const Icon(
                                    Icons.add_comment_outlined,
                                    size: 16,
                                  ),
                                  onPressed: () {
                                    store.createConversation(
                                      projectId: project.id,
                                      title: 'New Conversation',
                                    );
                                    onOpenConversation?.call();
                                  },
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Project Actions',
                                  icon: const Icon(Icons.more_vert, size: 16),
                                  onSelected: (action) {
                                    switch (action) {
                                      case 'rename':
                                        showDialog<void>(
                                          context: context,
                                          builder: (_) => RenameTitleDialog(
                                            dialogTitle: 'Rename Project',
                                            initialTitle: project.name,
                                            onSave: (name) =>
                                                store.updateProject(
                                                  project.copyWith(name: name),
                                                ),
                                          ),
                                        );
                                      case 'archive':
                                        _setProjectArchived(
                                          context,
                                          project,
                                          archived: !project.isArchived,
                                        );
                                      case 'delete':
                                        showDialog<void>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const Text('Delete Project'),
                                            content: Text(
                                              'Remove "${project.name}" from CodeFusion? Files on disk are not deleted.',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.of(ctx).pop(),
                                                child: const Text('Cancel'),
                                              ),
                                              FilledButton(
                                                onPressed: () {
                                                  store.deleteProject(
                                                    project.id,
                                                  );
                                                  Navigator.of(ctx).pop();
                                                },
                                                child: const Text('Delete'),
                                              ),
                                            ],
                                          ),
                                        );
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(
                                      value: 'rename',
                                      child: Text('Rename'),
                                    ),
                                    PopupMenuItem(
                                      value: 'archive',
                                      child: Text(
                                        project.isArchived
                                            ? 'Unarchive'
                                            : 'Archive',
                                      ),
                                    ),
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Delete'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          selected: store.selectedProjectId.value == project.id,
                          onTap: () {
                            store.selectProject(project.id);
                            onOpenConversation?.call();
                          },
                        ),
                      ),
                      if (!project.isCollapsed)
                        for (final conv in store.visibleConversationsFor(
                          project.id,
                        ))
                          Padding(
                            padding: const EdgeInsets.only(left: 24),
                            child: HoverReveal.row(
                              selected:
                                  store.selectedConversationId.value == conv.id,
                              builder: (context, revealed) => ListTile(
                                dense: true,
                                leading: Icon(
                                  _statusIcon(conv.status),
                                  size: 15,
                                  color: _statusColor(context, conv.status),
                                ),
                                title: Text(
                                  conv.title,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                subtitle: Text(
                                  '${conv.provider.displayName}${conv.model != null ? ' • ${conv.model}' : ''}${conv.isArchived ? ' • archived' : ''}',
                                  style: const TextStyle(fontSize: 10),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (conv.isArchived)
                                      IconButton(
                                        tooltip: 'Unarchive',
                                        icon: const Icon(
                                          Icons.unarchive_outlined,
                                          size: 16,
                                        ),
                                        onPressed: () =>
                                            _setConversationArchived(
                                              context,
                                              conv,
                                              archived: false,
                                            ),
                                      ),
                                    HoverReveal.actions(
                                      revealed: revealed,
                                      child: PopupMenuButton<String>(
                                        tooltip: 'Conversation Actions',
                                        iconSize: 16,
                                        onSelected: (action) {
                                          switch (action) {
                                            case 'rename':
                                              showDialog<void>(
                                                context: context,
                                                builder: (_) =>
                                                    RenameTitleDialog(
                                                      dialogTitle:
                                                          'Rename Conversation',
                                                      initialTitle: conv.title,
                                                      onSave: (title) => store
                                                          .updateConversation(
                                                            conv.copyWith(
                                                              title: title,
                                                            ),
                                                          ),
                                                    ),
                                              );
                                            case 'archive':
                                              _setConversationArchived(
                                                context,
                                                conv,
                                                archived: !conv.isArchived,
                                              );
                                            case 'pin':
                                              store.updateConversation(
                                                conv.copyWith(
                                                  isPinned: !conv.isPinned,
                                                ),
                                              );
                                            case 'delete':
                                              store.deleteConversation(
                                                project.id,
                                                conv.id,
                                              );
                                          }
                                        },
                                        itemBuilder: (_) => [
                                          const PopupMenuItem(
                                            value: 'rename',
                                            child: Text('Rename'),
                                          ),
                                          PopupMenuItem(
                                            value: 'pin',
                                            child: Text(
                                              conv.isPinned ? 'Unpin' : 'Pin',
                                            ),
                                          ),
                                          PopupMenuItem(
                                            value: 'archive',
                                            child: Text(
                                              conv.isArchived
                                                  ? 'Unarchive'
                                                  : 'Archive',
                                            ),
                                          ),
                                          const PopupMenuItem(
                                            value: 'delete',
                                            child: Text('Delete Conversation'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                selected:
                                    store.selectedConversationId.value ==
                                    conv.id,
                                onTap: () {
                                  store.openConversation(conv.id);
                                  onOpenConversation?.call();
                                },
                              ),
                            ),
                          ),
                      if (!project.isCollapsed) _archivedLink(project.id),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// "N archived · Show" / "Hide archived" toggle under a project's chats.
  /// It stays visible in both states, so archived chats can always be
  /// brought back.
  Widget _archivedLink(String projectId) {
    final count = store.archivedConversationCount(projectId);
    if (count == 0) return const SizedBox.shrink();
    final showing = store.showArchivedConversations;
    return Padding(
      padding: const EdgeInsets.only(left: 24),
      child: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: ValueKey('toggle-archived-$projectId'),
          icon: const Icon(Icons.inventory_2_outlined, size: 14),
          label: Text(
            showing.value ? 'Hide archived' : '$count archived · Show',
            style: const TextStyle(fontSize: 11),
          ),
          onPressed: () => showing.value = !showing.value,
        ),
      ),
    );
  }

  void _setConversationArchived(
    BuildContext context,
    Conversation conv, {
    required bool archived,
  }) {
    store.updateConversation(conv.copyWith(isArchived: archived));
    if (archived) {
      _showUndo(
        context,
        'Archived "${conv.title}"',
        () => store.updateConversation(conv.copyWith(isArchived: false)),
      );
    }
  }

  void _setProjectArchived(
    BuildContext context,
    Project project, {
    required bool archived,
  }) {
    store.updateProject(project.copyWith(isArchived: archived));
    if (archived) {
      _showUndo(
        context,
        'Archived "${project.name}"',
        () => store.updateProject(project.copyWith(isArchived: false)),
      );
    }
  }

  /// Auto-dismissing confirmation with an Undo action.
  void _showUndo(BuildContext context, String message, VoidCallback undo) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          persist: false,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(label: 'Undo', onPressed: undo),
        ),
      );
  }

  IconData _statusIcon(ConversationStatus status) => switch (status) {
    ConversationStatus.idle => Icons.chat_bubble_outline,
    ConversationStatus.working => Icons.sync,
    ConversationStatus.waitingForPermission => Icons.gpp_maybe,
    ConversationStatus.waitingForInput => Icons.help_outline,
    ConversationStatus.reviewReady => Icons.rate_review,
    ConversationStatus.completed => Icons.check_circle_outline,
    ConversationStatus.failed => Icons.error_outline,
  };

  Color _statusColor(BuildContext context, ConversationStatus status) {
    final cf = context.cfColors;
    final scheme = Theme.of(context).colorScheme;
    return switch (status) {
      ConversationStatus.idle => scheme.outline,
      ConversationStatus.working => cf.info,
      ConversationStatus.waitingForPermission => cf.warning,
      ConversationStatus.waitingForInput => cf.modified,
      ConversationStatus.reviewReady => scheme.tertiary,
      ConversationStatus.completed => cf.added,
      ConversationStatus.failed => cf.removed,
    };
  }
}
