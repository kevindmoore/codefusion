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
  bool _treeMode = true;
  final Set<String> _collapsedDirs = {};
  final Set<String> _collapsedStagedDirs = {};
  late final MultiSplitViewController _splitController =
      MultiSplitViewController(
        areas: [Area(flex: 0.42, min: 0.2), Area(flex: 0.58, min: 0.28)],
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
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  IconButton(
                    tooltip: _treeMode
                        ? 'Switch to Flat List'
                        : 'Switch to Tree',
                    icon: Icon(
                      _treeMode ? Icons.account_tree : Icons.list,
                      size: 18,
                    ),
                    onPressed: () => setState(() => _treeMode = !_treeMode),
                  ),
                  if (_treeMode) ...[
                    IconButton(
                      tooltip: 'Collapse All',
                      icon: const Icon(Icons.unfold_less, size: 18),
                      onPressed: () {
                        final dirs = <String>{};
                        for (final f in widget.store.changedFiles.value) {
                          final parts = f.path.split('/');
                          for (var i = 1; i < parts.length; i++) {
                            dirs.add(parts.sublist(0, i).join('/'));
                          }
                        }
                        setState(() {
                          _collapsedDirs.addAll(dirs);
                          _collapsedStagedDirs.addAll(dirs);
                        });
                      },
                    ),
                    IconButton(
                      tooltip: 'Expand All',
                      icon: const Icon(Icons.unfold_more, size: 18),
                      onPressed: () => setState(() {
                        _collapsedDirs.clear();
                        _collapsedStagedDirs.clear();
                      }),
                    ),
                  ],
                  IconButton(
                    tooltip: 'Refresh Changed Files',
                    icon: const Icon(Icons.refresh, size: 18),
                    onPressed: () => widget.store.refreshChangedFiles(),
                  ),
                  IconButton(
                    tooltip: 'Stage All',
                    icon: const Icon(Icons.playlist_add, size: 18),
                    onPressed: () => widget.store.stageFiles(const []),
                  ),
                  IconButton(
                    tooltip: 'Stage All with Comment',
                    icon: const Icon(Icons.note_add_outlined, size: 18),
                    onPressed: () => _stageWithComment(const []),
                  ),
                ],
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
          child: MultiSplitView(
            axis: Axis.vertical,
            controller: _splitController,
            dividerBuilder:
                (axis, index, resizable, dragging, highlighted, theme) {
                  return Container(
                    height: 5,
                    color: dragging || highlighted
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).dividerColor,
                  );
                },
            builder: (context, area) {
              if (area.index == 0) {
                return SignalBuilder(
                  builder: (context) {
                    final allFiles = widget.store.changedFiles.value;
                    final turnFilter = widget.store.turnFileFilter.value;
                    final staged = widget.store.stagedFilePaths.value;
                    final selectedPath =
                        widget.store.selectedChangedFilePath.value;
                    final reviewed = widget.store.reviewedFilePaths.value;
                    final q = _query.toLowerCase();
                    final unstagedFiles = allFiles
                        .where(
                          (f) =>
                              !staged.contains(f.path) &&
                              (turnFilter == null ||
                                  turnFilter.contains(f.path)) &&
                              f.path.toLowerCase().contains(q),
                        )
                        .toList();
                    return GitFileTreeList(
                      files: unstagedFiles,
                      selectedPath: selectedPath,
                      reviewedPaths: reviewed,
                      collapsedDirs: _collapsedDirs,
                      treeMode: _treeMode,
                      isStagedSection: false,
                      emptyText: staged.isNotEmpty
                          ? 'All changes staged below.'
                          : 'No changed files.',
                      onToggleDir: (dir) => setState(() {
                        if (!_collapsedDirs.remove(dir)) {
                          _collapsedDirs.add(dir);
                        }
                      }),
                      onSelectFile: (path) {
                        widget.store.selectChangedFile(path);
                        widget.onFileSelected();
                      },
                      onToggleStage: (paths) => widget.store.stageFiles(paths),
                      onStageWithComment: _stageWithComment,
                    );
                  },
                );
              }
              return SignalBuilder(
                builder: (context) {
                  final allFiles = widget.store.changedFiles.value;
                  final staged = widget.store.stagedFilePaths.value;
                  final selectedPath =
                      widget.store.selectedChangedFilePath.value;
                  final reviewed = widget.store.reviewedFilePaths.value;
                  final q = _query.toLowerCase();
                  final stagedFiles = [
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
                  ].where((f) => f.path.toLowerCase().contains(q)).toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (stagedFiles.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
                          child: Text(
                            'Staged Files (${stagedFiles.length})',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.green,
                            ),
                          ),
                        ),
                        Expanded(
                          child: GitFileTreeList(
                            files: stagedFiles,
                            selectedPath: selectedPath,
                            reviewedPaths: reviewed,
                            collapsedDirs: _collapsedStagedDirs,
                            treeMode: _treeMode,
                            isStagedSection: true,
                            emptyText: 'No staged files.',
                            onToggleDir: (dir) => setState(() {
                              if (!_collapsedStagedDirs.remove(dir)) {
                                _collapsedStagedDirs.add(dir);
                              }
                            }),
                            onSelectFile: (path) {
                              widget.store.selectChangedFile(path);
                              widget.onFileSelected();
                            },
                            onToggleStage: (paths) =>
                                widget.store.unstageFiles(paths),
                          ),
                        ),
                      ] else
                        const Expanded(
                          child: Center(
                            child: Text(
                              'No staged files.',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                      Flexible(
                        flex: 0,
                        child: SingleChildScrollView(
                          child: GitCommitBar(store: widget.store),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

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
      await widget.store.stageFiles(paths, comment: comment);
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
