import 'package:freezed_annotation/freezed_annotation.dart';

part 'git_models.freezed.dart';
part 'git_models.g.dart';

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
