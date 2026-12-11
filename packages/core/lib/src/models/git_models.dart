import 'package:freezed_annotation/freezed_annotation.dart';

part 'git_models.freezed.dart';
part 'git_models.g.dart';

/// A local branch, as the Git panel lists it.
class GitBranchInfo {
  const GitBranchInfo({
    required this.name,
    this.isCurrent = false,
    this.worktreePath,
    this.lastCommit = '',
  });

  factory GitBranchInfo.fromJson(Map<String, Object?> json) => GitBranchInfo(
    name: json['name'] as String,
    isCurrent: json['isCurrent'] == true,
    worktreePath: json['worktreePath'] as String?,
    lastCommit: (json['lastCommit'] as String?) ?? '',
  );

  final String name;

  /// Checked out in the worktree that was asked about.
  final bool isCurrent;

  /// The worktree that has it checked out, if any. Git lets a branch be
  /// checked out in only one worktree at a time.
  final String? worktreePath;

  /// When its last commit was made, as git words it ("2 days ago").
  final String lastCommit;

  Map<String, Object?> toJson() => {
    'name': name,
    'isCurrent': isCurrent,
    'worktreePath': ?worktreePath,
    'lastCommit': lastCommit,
  };
}

@freezed
abstract class GitBaseline with _$GitBaseline {
  const factory GitBaseline({
    required String assignmentId,
    required String repositoryDir,
    required String executionDir,
    required String branch,
    required String baseSha,
    String? worktreePath,
    required DateTime capturedAt,
  }) = _GitBaseline;

  factory GitBaseline.fromJson(Map<String, Object?> json) =>
      _$GitBaselineFromJson(json);
}

@freezed
abstract class GitWorktreeInfo with _$GitWorktreeInfo {
  const factory GitWorktreeInfo({
    required String path,
    required String headSha,
    String? branch,
    @Default(false) bool isMain,
  }) = _GitWorktreeInfo;

  factory GitWorktreeInfo.fromJson(Map<String, Object?> json) =>
      _$GitWorktreeInfoFromJson(json);
}

@freezed
abstract class GitChangedFile with _$GitChangedFile {
  const factory GitChangedFile({
    required String path,
    required String status,
    required int additions,
    required int deletions,
    @Default(false) bool isReviewed,
  }) = _GitChangedFile;

  factory GitChangedFile.fromJson(Map<String, Object?> json) =>
      _$GitChangedFileFromJson(json);
}

enum DiffLineKind { context, add, delete }

@freezed
abstract class DiffLine with _$DiffLine {
  const factory DiffLine({
    required DiffLineKind kind,
    required String content,
    int? oldLineNumber,
    int? newLineNumber,
  }) = _DiffLine;

  factory DiffLine.fromJson(Map<String, Object?> json) =>
      _$DiffLineFromJson(json);
}

@freezed
abstract class DiffHunk with _$DiffHunk {
  const factory DiffHunk({
    required String header,
    required int oldStart,
    required int oldCount,
    required int newStart,
    required int newCount,
    @Default(<DiffLine>[]) List<DiffLine> lines,
  }) = _DiffHunk;

  factory DiffHunk.fromJson(Map<String, Object?> json) =>
      _$DiffHunkFromJson(json);
}
