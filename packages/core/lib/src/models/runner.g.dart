// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'runner.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_RunnerConfig _$RunnerConfigFromJson(Map<String, dynamic> json) =>
    _RunnerConfig(
      id: json['id'] as String,
      projectId: json['projectId'] as String,
      name: json['name'] as String,
      executable: json['executable'] as String,
      arguments:
          (json['arguments'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
      workingDirectory: json['workingDirectory'] as String?,
      environment:
          (json['environment'] as Map<String, dynamic>?)?.map(
            (k, e) => MapEntry(k, e as String),
          ) ??
          const <String, String>{},
      moduleId: json['moduleId'] as String? ?? 'custom',
      timeoutSeconds: (json['timeoutSeconds'] as num?)?.toInt(),
    );

Map<String, dynamic> _$RunnerConfigToJson(_RunnerConfig instance) =>
    <String, dynamic>{
      'id': instance.id,
      'projectId': instance.projectId,
      'name': instance.name,
      'executable': instance.executable,
      'arguments': instance.arguments,
      'workingDirectory': instance.workingDirectory,
      'environment': instance.environment,
      'moduleId': instance.moduleId,
      'timeoutSeconds': instance.timeoutSeconds,
    };

_ProcessLogEvent _$ProcessLogEventFromJson(Map<String, dynamic> json) =>
    _ProcessLogEvent(
      processId: json['processId'] as String,
      isError: json['isError'] as bool,
      line: json['line'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
    );

Map<String, dynamic> _$ProcessLogEventToJson(_ProcessLogEvent instance) =>
    <String, dynamic>{
      'processId': instance.processId,
      'isError': instance.isError,
      'line': instance.line,
      'timestamp': instance.timestamp.toIso8601String(),
    };
