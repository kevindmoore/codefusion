import 'dart:typed_data';

import 'package:codefusion/features/home/state/workspace_message_queue.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/external_editor.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

/// Latest refresh request per store. Refreshes overlap (watcher bursts, turn
/// completion, user actions); only the newest may publish its result, so a
/// slow, older snapshot never overwrites a newer, fuller one.
final _refreshSeq = Expando<int>('changedFilesRefreshSeq');

extension WorkspaceGitActions on WorkspaceStore {
  /// What the change list is compared with. Uncommitted work is measured
  /// against HEAD: the Host's baseline on a branch is where it split from
  /// main, which would also list everything already committed on the branch.
  /// A repo with no commits yet keeps the baseline (the empty tree).
  String _compareRev(GitBaseline baseline) =>
      comparisonMode.value == GitComparisonMode.uncommitted &&
          baseline.baseSha != '4b825dc642cb6eb9a060e54bf8d69288fbee4904'
      ? 'HEAD'
      : baseline.baseSha;

  Future<void> refreshChangedFiles({bool forceBaseline = false}) async {
    final proj = selectedProject.value;
    if (proj == null || !client.isConnected) return;
    final seq = (_refreshSeq[this] ?? 0) + 1;
    _refreshSeq[this] = seq;
    // A refresh for a project the user has since left is stale too.
    bool isStale() =>
        _refreshSeq[this] != seq || selectedProjectId.value != proj.id;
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
        if (isStale()) return;
        activeBaseline.value = baseline;
      } catch (_) {
        if (!isStale()) changedFiles.value = const [];
        return;
      }
    }
    final results = await Future.wait([
      client.getChangedFiles(
        baseline.executionDir,
        _compareRev(baseline),
        mode: comparisonMode.value.name,
      ),
      client.listStagedPaths(baseline.executionDir),
      // Working tree vs index (plus untracked): which files still have
      // unstaged edits, so a partly staged file stays in the change list.
      client.getChangedFiles(
        baseline.executionDir,
        baseline.baseSha,
        mode: GitComparisonMode.unstaged.name,
      ),
    ]);
    if (isStale()) return;
    final files = results[0] as List<GitChangedFile>;
    final staged = (results[1] as List<String>).toSet();
    final unstaged = {
      for (final f in results[2] as List<GitChangedFile>) f.path,
    };
    stagedFilePaths.value = staged;
    partiallyStagedPaths.value = staged.intersection(unstaged);
    changedFiles.value = files;
    final selected = selectedChangedFilePath.value;
    if (files.isEmpty) return;
    if (selected == null || !files.any((f) => f.path == selected)) {
      await selectChangedFile(files.first.path);
    } else {
      // The open file may have changed on disk with the same path and counts,
      // so its diff is always fetched again.
      // Only loads it: the user may pick another file meanwhile.
      await _loadHunks(selected);
      diffRevision.value++;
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
    // The staged list always mirrors git. Without the Host nothing is staged,
    // so nothing moves; faking it here showed files as staged that git never
    // staged.
    if (dir == null || !client.isConnected) return;
    await client.stageFiles(dir, paths);
    await refreshChangedFiles();
  }

  Future<void> unstageFiles(List<String> paths) async {
    final dir =
        activeBaseline.value?.executionDir ?? selectedProject.value?.rootPath;
    if (dir == null || !client.isConnected) return;
    await client.unstageFiles(dir, paths);
    await refreshChangedFiles();
  }

  Future<void> stageHunk(String filePath, DiffHunk hunk) async {
    final dir =
        activeBaseline.value?.executionDir ?? selectedProject.value?.rootPath;
    if (dir == null || !client.isConnected) return;
    await client.stageHunk(dir, filePath, hunk);
    await refreshChangedFiles();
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

  /// Has AI describe the changes and puts the text in the commit message
  /// box, in place of what was there (which it was given as notes). Anything
  /// typed meanwhile is kept above it.
  Future<void> suggestCommitMessage() async {
    final projectId = selectedProjectId.value;
    final dir =
        activeBaseline.value?.executionDir ?? selectedProject.value?.rootPath;
    if (dir == null || !client.isConnected) {
      throw StateError('Connect to Host and select a project first.');
    }
    final before = commitDraftMessage.value;
    final message = await client.suggestCommitMessage(dir, notes: before);
    // The box is shared, so an answer for a project the user has left would
    // end up in the wrong commit.
    if (selectedProjectId.value != projectId || message.isEmpty) return;
    if (commitDraftMessage.value == before) {
      commitDraftMessage.value = message;
    } else {
      appendCommitNote(message);
    }
  }

  Future<String?> pushChanges() async {
    final dir =
        activeBaseline.value?.executionDir ?? selectedProject.value?.rootPath;
    if (dir == null || !client.isConnected) return null;
    return client.pushChanges(dir);
  }

  /// Shows only the turn's [files] in Review Changes, opening [open] (or the
  /// first of them).
  Future<void> reviewTurnFiles(
    List<GitChangedFile> files, {
    GitChangedFile? open,
  }) async {
    turnFileFilter.value = files.map((f) => f.path).toSet();
    await refreshChangedFiles();
    if (files.isNotEmpty) {
      await selectChangedFile((open ?? files.first).path);
    } else {
      // Nothing to review: don't leave an out-of-scope diff on screen.
      selectedChangedFilePath.value = null;
    }
  }

  Future<void> selectChangedFile(String filePath) async {
    selectedChangedFilePath.value = filePath;
    await _loadHunks(filePath);
  }

  Future<void> _loadHunks(String filePath) async {
    final baseline = activeBaseline.value;
    if (baseline != null && client.isConnected) {
      final hunks = await client.getFileDiff(
        baseline.executionDir,
        _compareRev(baseline),
        filePath,
        mode: comparisonMode.value.name,
      );
      hunksByFile.value = {...hunksByFile.value, filePath: hunks};
    }
  }

  /// Both sides of a changed image, compared the same way as its text diff.
  Future<({Uint8List? before, Uint8List? after, bool tooLarge})?>
  changedFileImages(String filePath) async {
    final baseline = activeBaseline.value;
    if (baseline == null || !client.isConnected) return null;
    return client.getFileImages(
      baseline.executionDir,
      _compareRev(baseline),
      filePath,
      mode: comparisonMode.value.name,
    );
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
    bool deleted = false,
    String lineText = '',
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
          deleted: deleted,
          lineText: lineText,
        ),
      ],
    };
  }

  void updateReviewComment(ReviewComment comment, String text) =>
      _replaceReviewComments(comment.filePath, [
        for (final c
            in reviewCommentsByFile.value[comment.filePath] ??
                const <ReviewComment>[])
          c.id == comment.id ? c.copyWith(text: text) : c,
      ]);

  void removeReviewComment(ReviewComment comment) =>
      _replaceReviewComments(comment.filePath, [
        for (final c
            in reviewCommentsByFile.value[comment.filePath] ??
                const <ReviewComment>[])
          if (c.id != comment.id) c,
      ]);

  void _replaceReviewComments(String filePath, List<ReviewComment> comments) {
    final next = {...reviewCommentsByFile.value};
    if (comments.isEmpty) {
      next.remove(filePath);
    } else {
      next[filePath] = comments;
    }
    reviewCommentsByFile.value = next;
  }

  /// The comments on [paths], in that file order, then by line.
  List<ReviewComment> reviewCommentsFor(Iterable<String> paths) => [
    for (final p in paths)
      ...[...?reviewCommentsByFile.value[p]]
        ..sort((a, b) => a.lineNumber.compareTo(b.lineNumber)),
  ];

  /// Sends the comments on [paths] to the selected conversation as one
  /// message and clears them. Returns how many were sent; 0 when there's no
  /// conversation or nothing to send.
  Future<int> sendReviewComments(Iterable<String> paths) async {
    final cid = selectedConversationId.value;
    final comments = reviewCommentsFor(paths);
    if (cid == null || comments.isEmpty) return 0;
    final sent = {for (final c in comments) c.filePath};
    reviewCommentsByFile.value = {
      for (final e in reviewCommentsByFile.value.entries)
        if (!sent.contains(e.key)) e.key: e.value,
    };
    // Waits for a running turn; never stops it.
    await queueMessage(cid, ReviewComment.message(comments));
    return comments.length;
  }

  /// The name of the editor files open in for the selected project, such as
  /// "IntelliJ IDEA" or "Zed".
  String get externalEditorName =>
      ExternalEditor.label(ExternalEditor.toolIdFor(selectedProject.value));

  Future<void> openInExternalEditor(String filePath, {int? line}) async {
    final proj = selectedProject.value;
    final conv = selectedConversation.value;
    final executionDir = conv?.worktreePath ?? proj?.rootPath;
    if (!client.isConnected) return;
    await client.openInExternalTool(
      toolId: ExternalEditor.toolIdFor(proj),
      targetPath: filePath,
      projectRoot: executionDir,
      line: line,
    );
  }
}
