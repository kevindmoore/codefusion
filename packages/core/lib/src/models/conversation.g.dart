// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'conversation.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Conversation _$ConversationFromJson(Map<String, dynamic> json) =>
    _Conversation(
      id: json['id'] as String,
      projectId: json['projectId'] as String,
      title: json['title'] as String,
      provider:
          $enumDecodeNullable(_$ProviderKindEnumMap, json['provider']) ??
          ProviderKind.claudeCode,
      model: json['model'] as String?,
      effort: json['effort'] as String?,
      nativeSessionId: json['nativeSessionId'] as String?,
      worktreePath: json['worktreePath'] as String?,
      status:
          $enumDecodeNullable(_$ConversationStatusEnumMap, json['status']) ??
          ConversationStatus.idle,
      isHidden: json['isHidden'] as bool? ?? false,
      isArchived: json['isArchived'] as bool? ?? false,
      isPinned: json['isPinned'] as bool? ?? false,
      lifeosEnabled: json['lifeosEnabled'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );

Map<String, dynamic> _$ConversationToJson(_Conversation instance) =>
    <String, dynamic>{
      'id': instance.id,
      'projectId': instance.projectId,
      'title': instance.title,
      'provider': _$ProviderKindEnumMap[instance.provider]!,
      'model': instance.model,
      'effort': instance.effort,
      'nativeSessionId': instance.nativeSessionId,
      'worktreePath': instance.worktreePath,
      'status': _$ConversationStatusEnumMap[instance.status]!,
      'isHidden': instance.isHidden,
      'isArchived': instance.isArchived,
      'isPinned': instance.isPinned,
      'lifeosEnabled': instance.lifeosEnabled,
      'createdAt': instance.createdAt.toIso8601String(),
      'updatedAt': instance.updatedAt.toIso8601String(),
    };

const _$ProviderKindEnumMap = {
  ProviderKind.claudeCode: 'claudeCode',
  ProviderKind.codex: 'codex',
  ProviderKind.antigravity: 'antigravity',
  ProviderKind.grok: 'grok',
  ProviderKind.openCode: 'openCode',
  ProviderKind.lmStudio: 'lmStudio',
};

const _$ConversationStatusEnumMap = {
  ConversationStatus.idle: 'idle',
  ConversationStatus.working: 'working',
  ConversationStatus.waitingForPermission: 'waitingForPermission',
  ConversationStatus.waitingForInput: 'waitingForInput',
  ConversationStatus.reviewReady: 'reviewReady',
  ConversationStatus.completed: 'completed',
  ConversationStatus.failed: 'failed',
};
