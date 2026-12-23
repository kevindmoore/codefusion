import 'package:freezed_annotation/freezed_annotation.dart';

part 'project.freezed.dart';
part 'project.g.dart';

@freezed
abstract class Project with _$Project {
  const factory Project({
    required String id,
    required String name,
    required String rootPath,
    @Default(false) bool isFavorite,
    @Default(false) bool isCollapsed,
    @Default(false) bool isArchived,

    /// Set aside for later: listed under the Later tab instead of Active.
    @Default(false) bool isLater,
    String? preferredProvider,
    String? preferredModel,
    String? preferredExternalEditor,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) = _Project;

  factory Project.fromJson(Map<String, Object?> json) =>
      _$ProjectFromJson(json);
}
