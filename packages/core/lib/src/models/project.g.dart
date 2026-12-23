// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'project.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Project _$ProjectFromJson(Map<String, dynamic> json) => _Project(
  id: json['id'] as String,
  name: json['name'] as String,
  rootPath: json['rootPath'] as String,
  isFavorite: json['isFavorite'] as bool? ?? false,
  isCollapsed: json['isCollapsed'] as bool? ?? false,
  isArchived: json['isArchived'] as bool? ?? false,
  isLater: json['isLater'] as bool? ?? false,
  preferredProvider: json['preferredProvider'] as String?,
  preferredModel: json['preferredModel'] as String?,
  preferredExternalEditor: json['preferredExternalEditor'] as String?,
  createdAt: DateTime.parse(json['createdAt'] as String),
  updatedAt: DateTime.parse(json['updatedAt'] as String),
);

Map<String, dynamic> _$ProjectToJson(_Project instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'rootPath': instance.rootPath,
  'isFavorite': instance.isFavorite,
  'isCollapsed': instance.isCollapsed,
  'isArchived': instance.isArchived,
  'isLater': instance.isLater,
  'preferredProvider': instance.preferredProvider,
  'preferredModel': instance.preferredModel,
  'preferredExternalEditor': instance.preferredExternalEditor,
  'createdAt': instance.createdAt.toIso8601String(),
  'updatedAt': instance.updatedAt.toIso8601String(),
};
