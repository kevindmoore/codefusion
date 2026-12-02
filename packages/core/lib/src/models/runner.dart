import 'package:freezed_annotation/freezed_annotation.dart';

part 'runner.freezed.dart';
part 'runner.g.dart';

enum ProcessStatus { idle, running, completed, failed, cancelled, timedOut }

@freezed
abstract class RunnerConfig with _$RunnerConfig {
  const factory RunnerConfig({
    required String id,
    required String projectId,
    required String name,
    required String executable,
    @Default(<String>[]) List<String> arguments,
    String? workingDirectory,
    @Default(<String, String>{}) Map<String, String> environment,
    @Default('custom') String moduleId,
    int? timeoutSeconds,
  }) = _RunnerConfig;

  factory RunnerConfig.fromJson(Map<String, Object?> json) =>
      _$RunnerConfigFromJson(json);
}

@freezed
abstract class ProcessLogEvent with _$ProcessLogEvent {
  const factory ProcessLogEvent({
    required String processId,
    required bool isError,
    required String line,
    required DateTime timestamp,
  }) = _ProcessLogEvent;

  factory ProcessLogEvent.fromJson(Map<String, Object?> json) =>
      _$ProcessLogEventFromJson(json);
}
