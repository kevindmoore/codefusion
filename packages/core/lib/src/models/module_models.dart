import 'package:freezed_annotation/freezed_annotation.dart';

part 'module_models.freezed.dart';
part 'module_models.g.dart';

enum ModuleFieldType {
  text,
  number,
  boolean,
  select,
  filePath,
  directoryPath,
  argumentList,
}

@freezed
abstract class ModuleFieldSchema with _$ModuleFieldSchema {
  const factory ModuleFieldSchema({
    required String key,
    required String label,
    required ModuleFieldType type,
    @Default(false) bool required,
    String? defaultValue,
    @Default(<String>[]) List<String> options,
  }) = _ModuleFieldSchema;

  factory ModuleFieldSchema.fromJson(Map<String, Object?> json) =>
      _$ModuleFieldSchemaFromJson(json);
}

@freezed
abstract class DevelopmentModuleDefinition with _$DevelopmentModuleDefinition {
  const factory DevelopmentModuleDefinition({
    required String id,
    required String name,
    required String description,
    @Default(<ModuleFieldSchema>[]) List<ModuleFieldSchema> fields,
    @Default(<String>[]) List<String> supportedActions,
  }) = _DevelopmentModuleDefinition;

  factory DevelopmentModuleDefinition.fromJson(Map<String, Object?> json) =>
      _$DevelopmentModuleDefinitionFromJson(json);
}

@freezed
abstract class TargetDeviceInfo with _$TargetDeviceInfo {
  const factory TargetDeviceInfo({
    required String id,
    required String name,
    required String targetPlatform,
    @Default(false) bool isEmulator,
  }) = _TargetDeviceInfo;

  factory TargetDeviceInfo.fromJson(Map<String, Object?> json) =>
      _$TargetDeviceInfoFromJson(json);
}
