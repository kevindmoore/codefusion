import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

extension WorkspaceGitActions on WorkspaceStore {
  Future<void> refreshChangedFiles({bool forceBaseline = false}) async {
    final proj = selectedProject.value;
    if (proj == null || !client.isConnected) return;
    var baseline = forceBaseline ? null : activeBaseline.value;
    if (baseline == null ||
        baseline.baseSha == '4b825dc642cb6eb9a060e54bf8d69288fbee4904' ||
        comparisonMode.value == GitComparisonMode.uncommitted) {
      try {
        baseline = await client.captureBaseline(
          assignmentId: 'proj-${proj.id}',
          repositoryDir: proj.rootPath,
          executionDir: proj.rootPath,
        );
        activeBaseline.value = baseline;
      } catch (_) {
        changedFiles.value = const [];
        return;
      }
    }
    final results = await Future.wait([
      client.getChangedFiles(
        baseline.executionDir,
        baseline.baseSha,
        mode: comparisonMode.value.name,
      ),
      client.listStagedPaths(baseline.executionDir),
    ]);
    final files = results[0] as List<GitChangedFile>;
    final staged = (results[1] as List<String>).toSet();
    stagedFilePaths.value = staged;
    changedFiles.value = files;
    if (files.isNotEmpty &&
        (selectedChangedFilePath.value == null ||
            !files.any((f) => f.path == selectedChangedFilePath.value))) {
      await selectChangedFile(files.first.path);
    }
  }

  void toggleChangedDir(String dir, {bool staged = false}) {
    final target = staged ? collapsedStagedDirs : collapsedChangedDirs;
    final next = Set<String>.from(target.value);
    if (!next.remove(dir)) {
      next.add(dir);
    }
    target.value = next;
  }

  void collapseAllChangedDirs() {
    final dirs = <String>{};
    for (final f in changedFiles.value) {
      final parts = f.path.split('/');
      for (var i = 1; i < parts.length; i++) {
        dirs.add(parts.sublist(0, i).join('/'));
      }
    }
    collapsedChangedDirs.value = {...collapsedChangedDirs.value, ...dirs};
    collapsedStagedDirs.value = {...collapsedStagedDirs.value, ...dirs};
  }

  void expandAllChangedDirs() {
    collapsedChangedDirs.value = {};
    collapsedStagedDirs.value = {};
  }

  void appendCommitNote(String note) {
    final trimmed = note.trim();
    if (trimmed.isEmpty) return;
    final current = commitDraftMessage.value.trim();
    commitDraftMessage.value = current.isEmpty ? trimmed : '$current\n$trimmed';
  }

  Future<void> stageFiles(List<String> paths, {String? comment}) async {
    if (comment != null) appendCommitNote(comment);
    final dir =
        activeBaseline.value?.executionDir ?? selectedProject.value?.rootPath;
    if (dir == null) return;
    if (client.isConnected) {
      await client.stageFiles(dir, paths);
      await refreshChangedFiles();
    } else {
      final targets = paths.isEmpty
          ? changedFiles.value.map((f) => f.path)
          : paths;
      stagedFilePaths.value = {...stagedFilePaths.value, ...targets};
    }
  }

  Future<void> unstageFiles(List<String> paths) async {
    final dir =
        activeBaseline.value?.executionDir ?? selectedProject.value?.rootPath;
    if (dir == null) return;
    if (client.isConnected) {
      await client.unstageFiles(dir, paths);
      await refreshChangedFiles();
    } else if (paths.isEmpty) {
      stagedFilePaths.value = {};
    } else {
      final next = Set<String>.from(stagedFilePaths.value)..removeAll(paths);
      stagedFilePaths.value = next;
    }
  }

  Future<void> stageHunk(String filePath, DiffHunk hunk) async {
    final dir =
        activeBaseline.value?.executionDir ?? selectedProject.value?.rootPath;
    if (dir == null) return;
    if (client.isConnected) {
      await client.stageHunk(dir, filePath, hunk);
      await refreshChangedFiles();
    } else {
      stagedFilePaths.value = {...stagedFilePaths.value, filePath};
    }
  }

  Future<String?> commitStaged(String message) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return null;
    final dir =
        activeBaseline.value?.executionDir ?? selectedProject.value?.rootPath;
    if (dir == null || !client.isConnected) return null;
    final sha = await client.commitChanges(dir, trimmed);
    commitDraftMessage.value = '';
    activeBaseline.value = null;
    await refreshChangedFiles();
    return sha;
  }

  Future<void> reviewTurnFiles(List<GitChangedFile> files) async {
    turnFileFilter.value = files.map((f) => f.path).toSet();
    await refreshChangedFiles();
    if (files.isNotEmpty) {
      await selectChangedFile(files.first.path);
    }
  }

  Future<void> selectChangedFile(String filePath) async {
    selectedChangedFilePath.value = filePath;
    final baseline = activeBaseline.value;
    if (baseline != null && client.isConnected) {
      final hunks = await client.getFileDiff(
        baseline.executionDir,
        baseline.baseSha,
        filePath,
        mode: comparisonMode.value.name,
      );
      hunksByFile.value = {...hunksByFile.value, filePath: hunks};
    }
  }

  void toggleFileReviewed(String filePath) {
    final next = Set<String>.from(reviewedFilePaths.value);
    if (next.contains(filePath)) {
      next.remove(filePath);
    } else {
      next.add(filePath);
    }
    reviewedFilePaths.value = next;
  }

  void addReviewComment({
    required String filePath,
    required int lineNumber,
    required String text,
  }) {
    final existing =
        reviewCommentsByFile.value[filePath] ?? const <ReviewComment>[];
    reviewCommentsByFile.value = {
      ...reviewCommentsByFile.value,
      filePath: [
        ...existing,
        ReviewComment(
          id: 'rc-${DateTime.now().microsecondsSinceEpoch}',
          filePath: filePath,
          lineNumber: lineNumber,
          text: text,
          createdAt: DateTime.now().toUtc(),
        ),
      ],
    };
  }

  Future<void> openInExternalEditor(String filePath, {int? line}) async {
    final proj = selectedProject.value;
    final conv = selectedConversation.value;
    final executionDir = conv?.worktreePath ?? proj?.rootPath;
    if (!client.isConnected) return;
    await client.openInExternalTool(
      toolId: proj?.preferredExternalEditor ?? 'idea',
      targetPath: filePath,
      projectRoot: executionDir,
      line: line,
    );
  }
}
