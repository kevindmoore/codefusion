// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'setup_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_SetupItem _$SetupItemFromJson(Map<String, dynamic> json) => _SetupItem(
  id: json['id'] as String,
  name: json['name'] as String,
  kind: $enumDecode(_$SetupItemKindEnumMap, json['kind']),
  state: $enumDecode(_$SetupItemStateEnumMap, json['state']),
  location: json['location'] as String?,
  version: json['version'] as String?,
  detail: json['detail'] as String?,
  docsUrl: json['docsUrl'] as String,
  provider: json['provider'] as String?,
  installCommand: json['installCommand'] as String?,
);

Map<String, dynamic> _$SetupItemToJson(_SetupItem instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'kind': _$SetupItemKindEnumMap[instance.kind]!,
      'state': _$SetupItemStateEnumMap[instance.state]!,
      'location': instance.location,
      'version': instance.version,
      'detail': instance.detail,
      'docsUrl': instance.docsUrl,
      'provider': instance.provider,
      'installCommand': instance.installCommand,
    };

const _$SetupItemKindEnumMap = {
  SetupItemKind.provider: 'provider',
  SetupItemKind.modelServer: 'modelServer',
  SetupItemKind.tool: 'tool',
};

const _$SetupItemStateEnumMap = {
  SetupItemState.ready: 'ready',
  SetupItemState.missing: 'missing',
  SetupItemState.broken: 'broken',
};
