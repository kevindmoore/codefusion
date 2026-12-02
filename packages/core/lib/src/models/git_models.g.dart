// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'git_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_GitBaseline _$GitBaselineFromJson(Map<String, dynamic> json) => _GitBaseline(
  assignmentId: json['assignmentId'] as String,
  repositoryDir: json['repositoryDir'] as String,
  executionDir: json['executionDir'] as String,
  branch: json['branch'] as String,
  baseSha: json['baseSha'] as String,
  worktreePath: json['worktreePath'] as String?,
  capturedAt: DateTime.parse(json['capturedAt'] as String),
);

Map<String, dynamic> _$GitBaselineToJson(_GitBaseline instance) =>
    <String, dynamic>{
      'assignmentId': instance.assignmentId,
      'repositoryDir': instance.repositoryDir,
      'executionDir': instance.executionDir,
      'branch': instance.branch,
      'baseSha': instance.baseSha,
      'worktreePath': instance.worktreePath,
      'capturedAt': instance.capturedAt.toIso8601String(),
    };

_GitWorktreeInfo _$GitWorktreeInfoFromJson(Map<String, dynamic> json) =>
    _GitWorktreeInfo(
      path: json['path'] as String,
      headSha: json['headSha'] as String,
      branch: json['branch'] as String?,
      isMain: json['isMain'] as bool? ?? false,
    );

Map<String, dynamic> _$GitWorktreeInfoToJson(_GitWorktreeInfo instance) =>
    <String, dynamic>{
      'path': instance.path,
      'headSha': instance.headSha,
      'branch': instance.branch,
      'isMain': instance.isMain,
    };

_GitChangedFile _$GitChangedFileFromJson(Map<String, dynamic> json) =>
    _GitChangedFile(
      path: json['path'] as String,
      status: json['status'] as String,
      additions: (json['additions'] as num).toInt(),
      deletions: (json['deletions'] as num).toInt(),
      isReviewed: json['isReviewed'] as bool? ?? false,
    );

Map<String, dynamic> _$GitChangedFileToJson(_GitChangedFile instance) =>
    <String, dynamic>{
      'path': instance.path,
      'status': instance.status,
      'additions': instance.additions,
      'deletions': instance.deletions,
      'isReviewed': instance.isReviewed,
    };

_DiffLine _$DiffLineFromJson(Map<String, dynamic> json) => _DiffLine(
  kind: $enumDecode(_$DiffLineKindEnumMap, json['kind']),
  content: json['content'] as String,
  oldLineNumber: (json['oldLineNumber'] as num?)?.toInt(),
  newLineNumber: (json['newLineNumber'] as num?)?.toInt(),
);

Map<String, dynamic> _$DiffLineToJson(_DiffLine instance) => <String, dynamic>{
  'kind': _$DiffLineKindEnumMap[instance.kind]!,
  'content': instance.content,
  'oldLineNumber': instance.oldLineNumber,
  'newLineNumber': instance.newLineNumber,
};

const _$DiffLineKindEnumMap = {
  DiffLineKind.context: 'context',
  DiffLineKind.add: 'add',
  DiffLineKind.delete: 'delete',
};

_DiffHunk _$DiffHunkFromJson(Map<String, dynamic> json) => _DiffHunk(
  header: json['header'] as String,
  oldStart: (json['oldStart'] as num).toInt(),
  oldCount: (json['oldCount'] as num).toInt(),
  newStart: (json['newStart'] as num).toInt(),
  newCount: (json['newCount'] as num).toInt(),
  lines:
      (json['lines'] as List<dynamic>?)
          ?.map((e) => DiffLine.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <DiffLine>[],
);

Map<String, dynamic> _$DiffHunkToJson(_DiffHunk instance) => <String, dynamic>{
  'header': instance.header,
  'oldStart': instance.oldStart,
  'oldCount': instance.oldCount,
  'newStart': instance.newStart,
  'newCount': instance.newCount,
  'lines': instance.lines,
};
