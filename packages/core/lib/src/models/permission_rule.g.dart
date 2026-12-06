// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'permission_rule.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_PermissionRule _$PermissionRuleFromJson(Map<String, dynamic> json) =>
    _PermissionRule(
      id: json['id'] as String,
      pattern: json['pattern'] as String,
      allow: json['allow'] as bool,
      projectId: json['projectId'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );

Map<String, dynamic> _$PermissionRuleToJson(_PermissionRule instance) =>
    <String, dynamic>{
      'id': instance.id,
      'pattern': instance.pattern,
      'allow': instance.allow,
      'projectId': instance.projectId,
      'createdAt': instance.createdAt.toIso8601String(),
    };
