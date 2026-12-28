import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/git/git_file_tree_list.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// The staged files of the Changed Files panel that match [query].
class StagedFilesList extends StatelessWidget {
  const StagedFilesList({
    super.key,
    required this.store,
    required this.query,
    required this.onFileSelected,
    required this.onUnstage,
    required this.onEditFile,
    this.bar,
  });

  final WorkspaceStore store;
  final String query;
  final VoidCallback onFileSelected;
  final ValueChanged<List<String>> onUnstage;
  final ValueChanged<String> onEditFile;

  /// The commit bar, when the panel is too short to show it below the
  /// lists; it then scrolls together with this one.
  final Widget? bar;

  List<GitChangedFile> _files() {
    final allFiles = store.changedFiles.value;
    final turnFilter = store.turnFileFilter.value;
    final q = query.toLowerCase();
    return [
      for (final path in store.stagedFilePaths.value.toList()..sort())
        if ((turnFilter == null || turnFilter.contains(path)) &&
            path.toLowerCase().contains(q))
          allFiles.firstWhere(
            (f) => f.path == path,
            orElse: () => GitChangedFile(
              path: path,
              status: 'A',
              additions: 0,
              deletions: 0,
            ),
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final files = _files();
        final tree = files.isEmpty
            ? const Center(
                child: Text('No staged files.', style: TextStyle(fontSize: 11)),
              )
            : GitFileTreeList(
                files: files,
                selectedPath: store.selectedChangedFilePath.value,
                reviewedPaths: store.reviewedFilePaths.value,
                collapsedDirs: store.collapsedStagedDirs.value,
                treeMode: store.changedFilesTreeMode.value,
                isStagedSection: true,
                emptyText: 'No staged files.',
                onToggleDir: (dir) => store.toggleChangedDir(dir, staged: true),
                onSelectFile: (path) {
                  store.selectChangedFile(path);
                  onFileSelected();
                },
                onToggleStage: onUnstage,
                onEditFile: onEditFile,
                onOpenExternal: PlatformInfo.isMobile
                    ? null
                    : store.openInExternalEditor,
                externalEditorName: store.externalEditorName,
              );
        final header = files.isEmpty
            ? null
            : Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
                child: Text(
                  'Staged Files (${files.length})',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: context.cfColors.added,
                  ),
                ),
              );
        if (bar == null) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?header,
              Expanded(child: tree),
            ],
          );
        }
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              ?header,
              SizedBox(height: files.isEmpty ? 36 : 90, child: tree),
              ?bar,
            ],
          ),
        );
      },
    );
  }
}
