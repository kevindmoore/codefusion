import 'dart:async';

import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/app/hover_reveal.dart';
import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/projects/rename_title_dialog.dart';
import 'package:codefusion/services/macos_bookmark_service.dart';
import 'package:core/core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

Future<void> showAddProjectDialog(
  BuildContext context,
  WorkspaceStore store, {
  Future<String?> Function()? pickDirectory,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) =>
        _AddProjectDialog(store: store, pickDirectory: pickDirectory),
  );
}

class _AddProjectDialog extends StatefulWidget {
  const _AddProjectDialog({required this.store, this.pickDirectory});

  final WorkspaceStore store;
  final Future<String?> Function()? pickDirectory;

  @override
  State<_AddProjectDialog> createState() => _AddProjectDialogState();
}

class _AddProjectDialogState extends State<_AddProjectDialog> {
  final _pathCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  @override
  void dispose() {
    _pathCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Add Project'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _pathCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Project Directory Path',
                      hintText: '/Users/kevin/Projects/...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final selected =
                        await (widget.pickDirectory?.call() ??
                            getDirectoryPath(
                              confirmButtonText: 'Select Project',
                            ));
                    if (selected != null && selected.isNotEmpty) {
                      _pathCtrl.text = selected;
                      if (_nameCtrl.text.trim().isEmpty) {
                        _nameCtrl.text = selected.split('/').last;
                      }
                      if (widget.pickDirectory == null &&
                          getIt.isRegistered<MacosBookmarkService>()) {
                        unawaited(
                          getIt<MacosBookmarkService>().saveBookmarkForPath(
                            selected,
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.folder_open, size: 16),
                  label: const Text('Browse...'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Display Name (optional)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final path = _pathCtrl.text.trim();
            if (path.isEmpty) return;
            final name = _nameCtrl.text.trim();
            widget.store.addProject(path, name: name.isEmpty ? null : name);
            Navigator.of(context).pop();
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class ProjectsPanel extends StatelessWidget {
  const ProjectsPanel({super.key, required this.store, this.pickDirectory});

  final WorkspaceStore store;
  final Future<String?> Function()? pickDirectory;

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
                  final showHidden = store.showHiddenConversations.value;
                  return IconButton(
                    tooltip: showHidden ? 'Hide Hidden' : 'Show Hidden',
                    icon: Icon(
                      showHidden ? Icons.visibility : Icons.visibility_off,
                      size: 18,
                    ),
                    onPressed: () =>
                        store.showHiddenConversations.value = !showHidden,
                  );
                },
              ),
              SignalBuilder(
                builder: (context) {
                  final showArchived = store.showArchivedConversations.value;
                  return IconButton(
                    tooltip: showArchived ? 'Hide Archived' : 'Show Archived',
                    icon: Icon(
                      showArchived ? Icons.unarchive : Icons.archive_outlined,
                      size: 18,
                    ),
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
              store.showHiddenConversations.value;
              store.showArchivedConversations.value;
              store.providerFilter.value;

              if (projectList.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No projects match.'),
                  ),
                );
              }
              return ListView(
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
                                onPressed: () => store.createConversation(
                                  projectId: project.id,
                                  title: 'New Conversation',
                                ),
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
                                          onSave: (name) => store.updateProject(
                                            project.copyWith(name: name),
                                          ),
                                        ),
                                      );
                                    case 'archive':
                                      store.updateProject(
                                        project.copyWith(
                                          isArchived: !project.isArchived,
                                        ),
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
                                                store.deleteProject(project.id);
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
                        onTap: () => store.selectProject(project.id),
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
                                style: TextStyle(
                                  fontSize: 12,
                                  fontStyle: conv.isHidden
                                      ? FontStyle.italic
                                      : null,
                                ),
                              ),
                              subtitle: Text(
                                '${conv.provider.displayName}${conv.model != null ? ' • ${conv.model}' : ''}${conv.isArchived ? ' • archived' : ''}',
                                style: const TextStyle(fontSize: 10),
                              ),
                              trailing: HoverReveal.actions(
                                revealed: revealed,
                                child: PopupMenuButton<String>(
                                  iconSize: 16,
                                  onSelected: (action) {
                                    switch (action) {
                                      case 'rename':
                                        showDialog<void>(
                                          context: context,
                                          builder: (_) => RenameTitleDialog(
                                            dialogTitle: 'Rename Conversation',
                                            initialTitle: conv.title,
                                            onSave: (title) =>
                                                store.updateConversation(
                                                  conv.copyWith(title: title),
                                                ),
                                          ),
                                        );
                                      case 'hide':
                                        store.updateConversation(
                                          conv.copyWith(
                                            isHidden: !conv.isHidden,
                                          ),
                                        );
                                      case 'archive':
                                        store.updateConversation(
                                          conv.copyWith(
                                            isArchived: !conv.isArchived,
                                          ),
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
                                      value: 'hide',
                                      child: Text(
                                        conv.isHidden
                                            ? 'Restore Hidden'
                                            : 'Hide',
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'archive',
                                      child: Text(
                                        conv.isArchived
                                            ? 'Restore Archived'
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
                              selected:
                                  store.selectedConversationId.value == conv.id,
                              onTap: () => store.openConversation(conv.id),
                            ),
                          ),
                        ),
                  ],
                ],
              );
            },
          ),
        ),
      ],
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
