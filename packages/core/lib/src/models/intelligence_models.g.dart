// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'intelligence_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_MemoryEntry _$MemoryEntryFromJson(Map<String, dynamic> json) => _MemoryEntry(
  id: json['id'] as String,
  projectId: json['projectId'] as String?,
  scope: $enumDecode(_$MemoryScopeEnumMap, json['scope']),
  title: json['title'] as String,
  content: json['content'] as String,
  source: json['source'] as String,
  version: (json['version'] as num?)?.toInt() ?? 1,
  updatedAt: DateTime.parse(json['updatedAt'] as String),
);

Map<String, dynamic> _$MemoryEntryToJson(_MemoryEntry instance) =>
    <String, dynamic>{
      'id': instance.id,
      'projectId': instance.projectId,
      'scope': _$MemoryScopeEnumMap[instance.scope]!,
      'title': instance.title,
      'content': instance.content,
      'source': instance.source,
      'version': instance.version,
      'updatedAt': instance.updatedAt.toIso8601String(),
    };

const _$MemoryScopeEnumMap = {
  MemoryScope.userPreference: 'userPreference',
  MemoryScope.globalGuideline: 'globalGuideline',
  MemoryScope.projectInstruction: 'projectInstruction',
  MemoryScope.projectArchitecture: 'projectArchitecture',
  MemoryScope.projectDecision: 'projectDecision',
  MemoryScope.developmentLesson: 'developmentLesson',
};

_ProviderIntelligenceCapability _$ProviderIntelligenceCapabilityFromJson(
  Map<String, dynamic> json,
) => _ProviderIntelligenceCapability(
  provider: $enumDecode(_$ProviderKindEnumMap, json['provider']),
  supportsFullIntegration: json['supportsFullIntegration'] as bool,
  supportsWrappedContext: json['supportsWrappedContext'] as bool,
  note: json['note'] as String,
);

Map<String, dynamic> _$ProviderIntelligenceCapabilityToJson(
  _ProviderIntelligenceCapability instance,
) => <String, dynamic>{
  'provider': _$ProviderKindEnumMap[instance.provider]!,
  'supportsFullIntegration': instance.supportsFullIntegration,
  'supportsWrappedContext': instance.supportsWrappedContext,
  'note': instance.note,
};

const _$ProviderKindEnumMap = {
  ProviderKind.claudeCode: 'claudeCode',
  ProviderKind.codex: 'codex',
  ProviderKind.antigravity: 'antigravity',
  ProviderKind.grok: 'grok',
  ProviderKind.openCode: 'openCode',
  ProviderKind.lmStudio: 'lmStudio',
};

_IntelligenceStatus _$IntelligenceStatusFromJson(Map<String, dynamic> json) =>
    _IntelligenceStatus(
      frameworkId: json['frameworkId'] as String,
      isInstalled: json['isInstalled'] as bool,
      isEnabled: json['isEnabled'] as bool,
      version: json['version'] as String?,
      mode:
          $enumDecodeNullable(_$IntelligenceModeEnumMap, json['mode']) ??
          IntelligenceMode.standard,
      capabilities:
          (json['capabilities'] as List<dynamic>?)
              ?.map(
                (e) => ProviderIntelligenceCapability.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList() ??
          const <ProviderIntelligenceCapability>[],
    );

Map<String, dynamic> _$IntelligenceStatusToJson(_IntelligenceStatus instance) =>
    <String, dynamic>{
      'frameworkId': instance.frameworkId,
      'isInstalled': instance.isInstalled,
      'isEnabled': instance.isEnabled,
      'version': instance.version,
      'mode': _$IntelligenceModeEnumMap[instance.mode]!,
      'capabilities': instance.capabilities,
    };

const _$IntelligenceModeEnumMap = {
  IntelligenceMode.standard: 'standard',
  IntelligenceMode.wrapped: 'wrapped',
  IntelligenceMode.supervised: 'supervised',
};
