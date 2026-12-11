import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/git/branch_dialog.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/external_editor.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class _CreateWorktreeDialog extends StatefulWidget {
  const _CreateWorktreeDialog({
    required this.projectRoot,
    required this.onCreate,
  });

  final String projectRoot;
  final void Function(String branchName, String targetPath) onCreate;

  @override
  State<_CreateWorktreeDialog> createState() => _CreateWorktreeDialogState();
}

class _CreateWorktreeDialogState extends State<_CreateWorktreeDialog> {
  final _branchCtrl = TextEditingController();
  late final TextEditingController _pathCtrl;

  @override
  void initState() {
    super.initState();
    _pathCtrl = TextEditingController(text: '${widget.projectRoot}_wt');
  }

  @override
  void dispose() {
    _branchCtrl.dispose();
    _pathCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Create Git Worktree'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _branchCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'New Branch Name',
                hintText: 'feat/my-feature',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _pathCtrl,
              decoration: const InputDecoration(
                labelText: 'Worktree Directory Path',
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
            final branch = _branchCtrl.text.trim();
            final path = _pathCtrl.text.trim();
            if (branch.isEmpty || path.isEmpty) return;
            widget.onCreate(branch, path);
            Navigator.of(context).pop();
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class GitHistoryPanel extends StatefulWidget {
  const GitHistoryPanel({super.key, required this.store});

  final WorkspaceStore store;

  @override
  State<GitHistoryPanel> createState() => _GitHistoryPanelState();
}

class _GitHistoryPanelState extends State<GitHistoryPanel> {
  List<GitWorktreeInfo> _worktrees = const [];
  List<Map<String, String>> _commits = const [];
  String? _loadedForProjectId;

  Future<void> _load(Project project) async {
    _loadedForProjectId = project.id;
    if (!widget.store.client.isConnected) return;
    try {
      final wts = await widget.store.client.listWorktrees(project.rootPath);
      final log = await widget.store.client.getGitLog(project.rootPath);
      if (mounted) {
        setState(() {
          _worktrees = wts;
          _commits = log;
        });
      }
    } catch (_) {}
  }

  Future<void> _changeBranch(Project project, GitWorktreeInfo wt) async {
    final changed = await BranchDialog.show(
      context,
      client: widget.store.client,
      worktree: wt,
    );
    if (changed) await _load(project);
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final project = widget.store.selectedProject.value;
        if (project == null) {
          return const Center(
            child: Text('Select a project to view Git history.'),
          );
        }
        if (_loadedForProjectId != project.id &&
            widget.store.client.isConnected) {
          Future.microtask(() => _load(project));
        }

        return RefreshIndicator(
          onRefresh: () => _load(project),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(10),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Git Worktrees',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Create Worktree',
                    icon: const Icon(Icons.add, size: 16),
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => _CreateWorktreeDialog(
                        projectRoot: project.rootPath,
                        onCreate: (branch, path) async {
                          await widget.store.client.createWorktree(
                            repoDir: project.rootPath,
                            branchName: branch,
                            targetPath: path,
                          );
                          await _load(project);
                        },
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh Git History',
                    icon: const Icon(Icons.refresh, size: 16),
                    onPressed: () => _load(project),
                  ),
                ],
              ),
              if (_worktrees.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    'No worktrees loaded.',
                    style: TextStyle(fontSize: 12),
                  ),
                )
              else
                for (final wt in _worktrees)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      wt.isMain ? Icons.account_tree : Icons.call_split,
                      size: 16,
                    ),
                    title: Text(
                      wt.branch ?? 'detached',
                      style: const TextStyle(fontSize: 12),
                    ),
                    subtitle: Text(
                      wt.path,
                      style: const TextStyle(fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _changeBranch(project, wt),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: Key('switch-branch-${wt.path}'),
                          tooltip: 'Switch or Create Branch',
                          icon: const Icon(Icons.alt_route, size: 16),
                          onPressed: () => _changeBranch(project, wt),
                        ),
                        if (!PlatformInfo.isMobile)
                          IconButton(
                            tooltip: 'Open Worktree in External Editor',
                            icon: const Icon(Icons.open_in_new, size: 16),
                            onPressed: () =>
                                widget.store.client.openInExternalTool(
                                  toolId: ExternalEditor.toolIdFor(project),
                                  targetPath: wt.path,
                                ),
                          ),
                        if (!wt.isMain)
                          IconButton(
                            tooltip: 'Remove Worktree',
                            icon: const Icon(Icons.delete_outline, size: 16),
                            onPressed: () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Remove Worktree?'),
                                  content: Text('Remove ${wt.path}?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(false),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.of(ctx).pop(true),
                                      child: const Text('Remove'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed == true) {
                                await widget.store.client.removeWorktree(
                                  repoDir: project.rootPath,
                                  worktreePath: wt.path,
                                );
                                await _load(project);
                              }
                            },
                          ),
                      ],
                    ),
                  ),
              const Divider(),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'Recent Commits',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
              if (_commits.isEmpty)
                const Text('No commits loaded.', style: TextStyle(fontSize: 12))
              else
                for (final c in _commits)
                  ListTile(
                    dense: true,
                    leading: Text(
                      c['sha'] ?? '',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontFamilyFallback: monoFallback,
                        fontSize: 11,
                      ),
                    ),
                    title: Text(
                      c['message'] ?? '',
                      style: const TextStyle(fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${c['author'] ?? ''} • ${c['date'] ?? ''}',
                      style: const TextStyle(fontSize: 10),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}
