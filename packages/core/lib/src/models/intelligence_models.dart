import 'package:core/src/models/conversation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'intelligence_models.freezed.dart';
part 'intelligence_models.g.dart';

enum MemoryScope {
  userPreference,
  globalGuideline,
  projectInstruction,
  projectArchitecture,
  projectDecision,
  developmentLesson,
}

enum IntelligenceMode { standard, wrapped, supervised }

@freezed
abstract class MemoryEntry with _$MemoryEntry {
  const factory MemoryEntry({
    required String id,
    String? projectId,
    required MemoryScope scope,
    required String title,
    required String content,
    required String source, // e.g. 'codefusion', 'markdown', 'lifeos'
    @Default(1) int version,
    required DateTime updatedAt,
  }) = _MemoryEntry;

  factory MemoryEntry.fromJson(Map<String, Object?> json) =>
      _$MemoryEntryFromJson(json);
}

@freezed
abstract class ProviderIntelligenceCapability
    with _$ProviderIntelligenceCapability {
  const factory ProviderIntelligenceCapability({
    required ProviderKind provider,
    required bool supportsFullIntegration,
    required bool supportsWrappedContext,
    required String note,
  }) = _ProviderIntelligenceCapability;

  factory ProviderIntelligenceCapability.fromJson(Map<String, Object?> json) =>
      _$ProviderIntelligenceCapabilityFromJson(json);
}

@freezed
abstract class IntelligenceStatus with _$IntelligenceStatus {
  const factory IntelligenceStatus({
    required String frameworkId,
    required bool isInstalled,
    required bool isEnabled,
    String? version,
    @Default(IntelligenceMode.standard) IntelligenceMode mode,
    @Default(<ProviderIntelligenceCapability>[])
    List<ProviderIntelligenceCapability> capabilities,
  }) = _IntelligenceStatus;

  factory IntelligenceStatus.fromJson(Map<String, Object?> json) =>
      _$IntelligenceStatusFromJson(json);
}
