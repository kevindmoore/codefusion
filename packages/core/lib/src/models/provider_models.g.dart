// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'provider_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ProviderCapabilities _$ProviderCapabilitiesFromJson(
  Map<String, dynamic> json,
) => _ProviderCapabilities(
  kind: $enumDecode(_$ProviderKindEnumMap, json['kind']),
  displayName: json['displayName'] as String,
  supportsResume: json['supportsResume'] as bool? ?? false,
  supportsStreamingTools: json['supportsStreamingTools'] as bool? ?? false,
  supportsInteractivePermissions:
      json['supportsInteractivePermissions'] as bool? ?? false,
  supportsCancel: json['supportsCancel'] as bool? ?? false,
  usesLocalSubscription: json['usesLocalSubscription'] as bool? ?? false,
);

Map<String, dynamic> _$ProviderCapabilitiesToJson(
  _ProviderCapabilities instance,
) => <String, dynamic>{
  'kind': _$ProviderKindEnumMap[instance.kind]!,
  'displayName': instance.displayName,
  'supportsResume': instance.supportsResume,
  'supportsStreamingTools': instance.supportsStreamingTools,
  'supportsInteractivePermissions': instance.supportsInteractivePermissions,
  'supportsCancel': instance.supportsCancel,
  'usesLocalSubscription': instance.usesLocalSubscription,
};

const _$ProviderKindEnumMap = {
  ProviderKind.claudeCode: 'claudeCode',
  ProviderKind.codex: 'codex',
  ProviderKind.antigravity: 'antigravity',
  ProviderKind.grok: 'grok',
  ProviderKind.openCode: 'openCode',
  ProviderKind.lmStudio: 'lmStudio',
};

_ProviderSwitchContext _$ProviderSwitchContextFromJson(
  Map<String, dynamic> json,
) => _ProviderSwitchContext(
  conversationId: json['conversationId'] as String,
  fromProvider: $enumDecode(_$ProviderKindEnumMap, json['fromProvider']),
  toProvider: $enumDecode(_$ProviderKindEnumMap, json['toProvider']),
  handoffPrompt: json['handoffPrompt'] as String,
  modifiedFiles:
      (json['modifiedFiles'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const <String>[],
);

Map<String, dynamic> _$ProviderSwitchContextToJson(
  _ProviderSwitchContext instance,
) => <String, dynamic>{
  'conversationId': instance.conversationId,
  'fromProvider': _$ProviderKindEnumMap[instance.fromProvider]!,
  'toProvider': _$ProviderKindEnumMap[instance.toProvider]!,
  'handoffPrompt': instance.handoffPrompt,
  'modifiedFiles': instance.modifiedFiles,
};

_AgentEvent _$AgentEventFromJson(Map<String, dynamic> json) => _AgentEvent(
  conversationId: json['conversationId'] as String,
  kind: $enumDecode(_$AgentEventKindEnumMap, json['kind']),
  text: json['text'] as String?,
  nativeSessionId: json['nativeSessionId'] as String?,
  toolName: json['toolName'] as String?,
  toolInput: json['toolInput'] as String?,
  requestId: json['requestId'] as String?,
  errorMessage: json['errorMessage'] as String?,
  usage: json['usage'] as Map<String, dynamic>?,
);

Map<String, dynamic> _$AgentEventToJson(_AgentEvent instance) =>
    <String, dynamic>{
      'conversationId': instance.conversationId,
      'kind': _$AgentEventKindEnumMap[instance.kind]!,
      'text': instance.text,
      'nativeSessionId': instance.nativeSessionId,
      'toolName': instance.toolName,
      'toolInput': instance.toolInput,
      'requestId': instance.requestId,
      'errorMessage': instance.errorMessage,
      'usage': instance.usage,
    };

const _$AgentEventKindEnumMap = {
  AgentEventKind.sessionBound: 'sessionBound',
  AgentEventKind.textDelta: 'textDelta',
  AgentEventKind.toolCall: 'toolCall',
  AgentEventKind.toolError: 'toolError',
  AgentEventKind.permissionRequest: 'permissionRequest',
  AgentEventKind.usage: 'usage',
  AgentEventKind.completed: 'completed',
  AgentEventKind.failed: 'failed',
  AgentEventKind.cancelled: 'cancelled',
};
