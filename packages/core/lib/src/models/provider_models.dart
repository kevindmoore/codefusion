import 'package:core/src/models/conversation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'provider_models.freezed.dart';
part 'provider_models.g.dart';

@freezed
abstract class ProviderCapabilities with _$ProviderCapabilities {
  const factory ProviderCapabilities({
    required ProviderKind kind,
    required String displayName,
    @Default(false) bool supportsResume,
    @Default(false) bool supportsStreamingTools,
    @Default(false) bool supportsInteractivePermissions,
    @Default(false) bool supportsCancel,
    @Default(false) bool usesLocalSubscription,
  }) = _ProviderCapabilities;

  factory ProviderCapabilities.fromJson(Map<String, Object?> json) =>
      _$ProviderCapabilitiesFromJson(json);
}

@freezed
abstract class ProviderSwitchContext with _$ProviderSwitchContext {
  const factory ProviderSwitchContext({
    required String conversationId,
    required ProviderKind fromProvider,
    required ProviderKind toProvider,
    required String handoffPrompt,
    @Default(<String>[]) List<String> modifiedFiles,
  }) = _ProviderSwitchContext;

  factory ProviderSwitchContext.fromJson(Map<String, Object?> json) =>
      _$ProviderSwitchContextFromJson(json);
}

enum AgentEventKind {
  sessionBound,
  textDelta,
  toolCall,
  toolError,
  permissionRequest,

  /// A usage report; its data is in [AgentEvent.usage].
  usage,
  completed,
  failed,
  cancelled,
}

@freezed
abstract class AgentEvent with _$AgentEvent {
  const factory AgentEvent({
    required String conversationId,
    required AgentEventKind kind,
    String? text,
    String? nativeSessionId,
    String? toolName,
    String? toolInput,
    String? requestId,
    String? errorMessage,

    /// A [UsageSnapshot] as JSON, on [AgentEventKind.usage] events.
    Map<String, Object?>? usage,
  }) = _AgentEvent;

  factory AgentEvent.fromJson(Map<String, Object?> json) =>
      _$AgentEventFromJson(json);
}
