import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/files/file_editor_dialog.dart';
import 'package:codefusion/features/git/git_commit_bar.dart';
import 'package:codefusion/features/git/git_file_tree_list.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:signals/signals_flutter.dart';

class ChangedFilesPanel extends StatefulWidget {
  const ChangedFilesPanel({
    super.key,
    required this.store,
    required this.onFileSelected,
  });

  final WorkspaceStore store;
  final VoidCallback onFileSelected;

  @override
  State<ChangedFilesPanel> createState() => _ChangedFilesPanelState();
}

class _ChangedFilesPanelState extends State<ChangedFilesPanel> {
  String _query = '';

  /// One commit bar across the short and tall layouts below. Opening the
  /// phone keyboard makes the panel short; without this key the bar was
  /// rebuilt, its field lost focus, the keyboard closed, the panel grew
  /// back, and typing a commit message was impossible.
  final _commitBarKey = GlobalKey();
  late final MultiSplitViewController _splitController =
      MultiSplitViewController(
        // The change list gets most of the height; the staged list and
        // commit bar below are usually short.
        areas: [Area(flex: 0.66, min: 0.2), Area(flex: 0.34, min: 0.28)],
      );

  @override
  void dispose() {
    _splitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          child: SignalBuilder(
            builder: (context) {
              return DropdownButtonFormField<GitComparisonMode>(
                initialValue: widget.store.comparisonMode.value,
                isDense: true,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Comparison Mode',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: GitComparisonMode.allAssignment,
                    child: Text(
                      'All Assignment Changes',
                      style: TextStyle(fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: GitComparisonMode.uncommitted,
                    child: Text(
                      'Uncommitted Changes',
                      style: TextStyle(fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: GitComparisonMode.staged,
                    child: Text(
                      'Staged Changes',
                      style: TextStyle(fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: GitComparisonMode.unstaged,
                    child: Text(
                      'Unstaged Changes',
                      style: TextStyle(fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                onChanged: (mode) {
                  if (mode != null) {
                    widget.store.comparisonMode.value = mode;
                    widget.store.refreshChangedFiles();
                  }
                },
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Filter changed files...',
                  isDense: true,
                  prefixIcon: Icon(Icons.search, size: 16),
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 4),
              SignalBuilder(
                builder: (context) {
                  final treeMode = widget.store.changedFilesTreeMode.value;
                  return Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      IconButton(
                        tooltip: treeMode
                            ? 'Switch to Flat List'
                            : 'Switch to Tree',
                        icon: Icon(
                          treeMode ? Icons.account_tree : Icons.list,
                          size: 18,
                        ),
                        onPressed: () =>
                            widget.store.changedFilesTreeMode.value = !treeMode,
                      ),
                      if (treeMode) ...[
                        IconButton(
                          tooltip: 'Collapse All',
                          icon: const Icon(Icons.unfold_less, size: 18),
                          onPressed: widget.store.collapseAllChangedDirs,
                        ),
                        IconButton(
                          tooltip: 'Expand All',
                          icon: const Icon(Icons.unfold_more, size: 18),
                          onPressed: widget.store.expandAllChangedDirs,
                        ),
                      ],
                      IconButton(
                        tooltip: 'Refresh Changed Files',
                        icon: const Icon(Icons.refresh, size: 18),
                        onPressed: () => widget.store.refreshChangedFiles(
                          forceBaseline: true,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Stage All',
                        icon: const Icon(Icons.playlist_add, size: 18),
                        onPressed: () =>
                            _git(() => widget.store.stageFiles(const [])),
                      ),
                      IconButton(
                        tooltip: 'Stage All with Comment',
                        icon: const Icon(Icons.note_add_outlined, size: 18),
                        onPressed: () => _stageWithComment(const []),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        SignalBuilder(
          builder: (context) {
            final turnFilter = widget.store.turnFileFilter.value;
            if (turnFilter == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: InputChip(
                  label: Text(
                    'Turn files (${turnFilter.length})',
                    style: const TextStyle(fontSize: 11),
                  ),
                  visualDensity: VisualDensity.compact,
                  onDeleted: () => widget.store.turnFileFilter.value = null,
                ),
              ),
            );
          },
        ),
        Expanded(
          child: MultiSplitViewTheme(
            data: MultiSplitViewThemeData(dividerThickness: 14),
            child: MultiSplitView(
              axis: Axis.vertical,
              controller: _splitController,
              // A visible bar with a grip, so it reads as a draggable divider
              // between the change list and the staged list.
              dividerBuilder:
                  (axis, index, resizable, dragging, highlighted, theme) {
                    final scheme = Theme.of(context).colorScheme;
                    final active = dragging || highlighted;
                    final color = active ? scheme.primary : scheme.outline;
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(height: active ? 3 : 2, color: color),
                        Container(
                          width: 44,
                          height: 8,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    );
                  },
              builder: (context, area) {
                if (area.index == 0) {
                  return SignalBuilder(
                    builder: (context) {
                      final allFiles = widget.store.changedFiles.value;
                      final turnFilter = widget.store.turnFileFilter.value;
                      final staged = widget.store.stagedFilePaths.value;
                      final partial = widget.store.partiallyStagedPaths.value;
                      final selectedPath =
                          widget.store.selectedChangedFilePath.value;
                      final reviewed = widget.store.reviewedFilePaths.value;
                      final collapsedDirs =
                          widget.store.collapsedChangedDirs.value;
                      final treeMode = widget.store.changedFilesTreeMode.value;
                      final q = _query.toLowerCase();
                      // Only fully staged files leave this list; a file with
                      // more edits after staging shows in both, as in git.
                      final unstagedFiles = allFiles
                          .where(
                            (f) =>
                                (!staged.contains(f.path) ||
                                    partial.contains(f.path)) &&
                                (turnFilter == null ||
                                    turnFilter.contains(f.path)) &&
                                f.path.toLowerCase().contains(q),
                          )
                          .toList();
                      final tree = GitFileTreeList(
                        files: unstagedFiles,
                        selectedPath: selectedPath,
                        reviewedPaths: reviewed,
                        collapsedDirs: collapsedDirs,
                        treeMode: treeMode,
                        isStagedSection: false,
                        emptyText: turnFilter != null
                            ? 'None of the turn\'s files are listed here.'
                            : staged.isNotEmpty
                            ? 'All changes staged below.'
                            : 'No changed files.',
                        onToggleDir: widget.store.toggleChangedDir,
                        onSelectFile: (path) {
                          widget.store.selectChangedFile(path);
                          widget.onFileSelected();
                        },
                        onToggleStage: (paths) =>
                            _git(() => widget.store.stageFiles(paths)),
                        onStageWithComment: _stageWithComment,
                        onEditFile: _editFile,
                        onOpenExternal: PlatformInfo.isMobile
                            ? null
                            : widget.store.openInExternalEditor,
                        externalEditorName: widget.store.externalEditorName,
                      );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 2, 10, 2),
                            child: Text(
                              'Changes (${unstagedFiles.length})',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Expanded(
                            child: RefreshIndicator(
                              onRefresh: () => widget.store.refreshChangedFiles(
                                forceBaseline: true,
                              ),
                              child: tree,
                            ),
                          ),
                        ],
                      );
                    },
                  );
                }
                return SignalBuilder(
                  builder: (context) {
                    final allFiles = widget.store.changedFiles.value;
                    final staged = widget.store.stagedFilePaths.value;
                    final turnFilter = widget.store.turnFileFilter.value;
                    final selectedPath =
                        widget.store.selectedChangedFilePath.value;
                    final reviewed = widget.store.reviewedFilePaths.value;
                    final collapsedStagedDirs =
                        widget.store.collapsedStagedDirs.value;
                    final treeMode = widget.store.changedFilesTreeMode.value;
                    final q = _query.toLowerCase();
                    final stagedFiles =
                        [
                              for (final path in staged.toList()..sort())
                                allFiles.firstWhere(
                                  (f) => f.path == path,
                                  orElse: () => GitChangedFile(
                                    path: path,
                                    status: 'A',
                                    additions: 0,
                                    deletions: 0,
                                  ),
                                ),
                            ]
                            .where(
                              (f) =>
                                  (turnFilter == null ||
                                      turnFilter.contains(f.path)) &&
                                  f.path.toLowerCase().contains(q),
                            )
                            .toList();

                    final stagedTree = stagedFiles.isNotEmpty
                        ? GitFileTreeList(
                            files: stagedFiles,
                            selectedPath: selectedPath,
                            reviewedPaths: reviewed,
                            collapsedDirs: collapsedStagedDirs,
                            treeMode: treeMode,
                            isStagedSection: true,
                            emptyText: 'No staged files.',
                            onToggleDir: (dir) => widget.store.toggleChangedDir(
                              dir,
                              staged: true,
                            ),
                            onSelectFile: (path) {
                              widget.store.selectChangedFile(path);
                              widget.onFileSelected();
                            },
                            onToggleStage: (paths) =>
                                _git(() => widget.store.unstageFiles(paths)),
                            onEditFile: _editFile,
                            onOpenExternal: PlatformInfo.isMobile
                                ? null
                                : widget.store.openInExternalEditor,
                            externalEditorName: widget.store.externalEditorName,
                          )
                        : const Center(
                            child: Text(
                              'No staged files.',
                              style: TextStyle(fontSize: 11),
                            ),
                          );

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final header = stagedFiles.isNotEmpty
                            ? Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  6,
                                  10,
                                  2,
                                ),
                                child: Text(
                                  'Staged Files (${stagedFiles.length})',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: context.cfColors.added,
                                  ),
                                ),
                              )
                            : null;
                        if (constraints.maxHeight < 280) {
                          return SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ?header,
                                SizedBox(
                                  height: stagedFiles.isNotEmpty ? 90 : 36,
                                  child: stagedTree,
                                ),
                                GitCommitBar(
                                  key: _commitBarKey,
                                  store: widget.store,
                                ),
                              ],
                            ),
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ?header,
                            Expanded(child: stagedTree),
                            GitCommitBar(
                              key: _commitBarKey,
                              store: widget.store,
                            ),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _editFile(String path) =>
      showFileEditor(context, widget.store, path);

  Future<void> _stageWithComment(List<String> paths) async {
    final label = paths.isEmpty
        ? 'Stage All with Comment'
        : (paths.length == 1
              ? 'Stage ${paths.single.split('/').last} with Comment'
              : 'Stage ${paths.length} files with Comment');
    final comment = await showDialog<String>(
      context: context,
      builder: (ctx) => _StageCommentDialog(title: label),
    );
    if (comment != null) {
      await _git(() => widget.store.stageFiles(paths, comment: comment));
    }
  }

  /// Runs a stage or unstage, saying so when git refuses instead of the
  /// button silently doing nothing.
  Future<void> _git(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Git: ${'$e'.replaceFirst('Bad state: ', '')}')),
      );
    }
  }
}

class _StageCommentDialog extends StatefulWidget {
  const _StageCommentDialog({required this.title});

  final String title;

  @override
  State<_StageCommentDialog> createState() => _StageCommentDialogState();
}

class _StageCommentDialogState extends State<_StageCommentDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLines: 3,
        decoration: const InputDecoration(
          hintText: 'Note to add to commit message...',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
          child: const Text('Stage'),
        ),
      ],
    );
  }
}
