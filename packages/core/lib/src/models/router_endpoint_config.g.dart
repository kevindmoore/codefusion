// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'router_endpoint_config.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_RouterConfig _$RouterConfigFromJson(
  Map<String, dynamic> json,
) => _RouterConfig(
  backend:
      $enumDecodeNullable(
        _$RouterBackendEnumMap,
        RouterEndpointConfig._readBackend(json, 'backend'),
      ) ??
      RouterBackend.claude,
  claudeModel:
      json['claudeModel'] as String? ?? RouterEndpointConfig.defaultClaudeModel,
  baseUrl: json['baseUrl'] as String? ?? '',
  model: json['model'] as String? ?? '',
  apiKey: json['apiKey'] as String?,
  reasoningEffort: json['reasoningEffort'] as String?,
  timeoutMs: (json['timeoutMs'] as num?)?.toInt() ?? 8000,
  allowFable: json['allowFable'] as bool? ?? false,
  fableDailyCap: (json['fableDailyCap'] as num?)?.toInt() ?? 5,
  routingTable:
      (json['routingTable'] as Map<String, dynamic>?)?.map(
        (k, e) =>
            MapEntry(k, (e as List<dynamic>).map((e) => e as String).toList()),
      ) ??
      const <String, List<String>>{},
  localModel: json['localModel'] as String? ?? '',
  localCells:
      (json['localCells'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      RouterEndpointConfig.defaultLocalCells,
);

Map<String, dynamic> _$RouterConfigToJson(_RouterConfig instance) =>
    <String, dynamic>{
      'backend': _$RouterBackendEnumMap[instance.backend]!,
      'claudeModel': instance.claudeModel,
      'baseUrl': instance.baseUrl,
      'model': instance.model,
      'apiKey': instance.apiKey,
      'reasoningEffort': instance.reasoningEffort,
      'timeoutMs': instance.timeoutMs,
      'allowFable': instance.allowFable,
      'fableDailyCap': instance.fableDailyCap,
      'routingTable': instance.routingTable,
      'localModel': instance.localModel,
      'localCells': instance.localCells,
    };

const _$RouterBackendEnumMap = {
  RouterBackend.claude: 'claude',
  RouterBackend.local: 'local',
};
