// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'module_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ModuleFieldSchema _$ModuleFieldSchemaFromJson(Map<String, dynamic> json) =>
    _ModuleFieldSchema(
      key: json['key'] as String,
      label: json['label'] as String,
      type: $enumDecode(_$ModuleFieldTypeEnumMap, json['type']),
      required: json['required'] as bool? ?? false,
      defaultValue: json['defaultValue'] as String?,
      options:
          (json['options'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
    );

Map<String, dynamic> _$ModuleFieldSchemaToJson(_ModuleFieldSchema instance) =>
    <String, dynamic>{
      'key': instance.key,
      'label': instance.label,
      'type': _$ModuleFieldTypeEnumMap[instance.type]!,
      'required': instance.required,
      'defaultValue': instance.defaultValue,
      'options': instance.options,
    };

const _$ModuleFieldTypeEnumMap = {
  ModuleFieldType.text: 'text',
  ModuleFieldType.number: 'number',
  ModuleFieldType.boolean: 'boolean',
  ModuleFieldType.select: 'select',
  ModuleFieldType.filePath: 'filePath',
  ModuleFieldType.directoryPath: 'directoryPath',
  ModuleFieldType.argumentList: 'argumentList',
};

_DevelopmentModuleDefinition _$DevelopmentModuleDefinitionFromJson(
  Map<String, dynamic> json,
) => _DevelopmentModuleDefinition(
  id: json['id'] as String,
  name: json['name'] as String,
  description: json['description'] as String,
  fields:
      (json['fields'] as List<dynamic>?)
          ?.map((e) => ModuleFieldSchema.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <ModuleFieldSchema>[],
  supportedActions:
      (json['supportedActions'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const <String>[],
);

Map<String, dynamic> _$DevelopmentModuleDefinitionToJson(
  _DevelopmentModuleDefinition instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'description': instance.description,
  'fields': instance.fields,
  'supportedActions': instance.supportedActions,
};

_TargetDeviceInfo _$TargetDeviceInfoFromJson(Map<String, dynamic> json) =>
    _TargetDeviceInfo(
      id: json['id'] as String,
      name: json['name'] as String,
      targetPlatform: json['targetPlatform'] as String,
      isEmulator: json['isEmulator'] as bool? ?? false,
    );

Map<String, dynamic> _$TargetDeviceInfoToJson(_TargetDeviceInfo instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'targetPlatform': instance.targetPlatform,
      'isEmulator': instance.isEmulator,
    };
