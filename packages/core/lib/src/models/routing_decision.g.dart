// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'routing_decision.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_RoutingDecision _$RoutingDecisionFromJson(Map<String, dynamic> json) =>
    _RoutingDecision(
      kind: json['kind'] as String,
      tier: (json['tier'] as num).toInt(),
      provider:
          $enumDecodeNullable(_$ProviderKindEnumMap, json['provider']) ??
          ProviderKind.claudeCode,
      model: json['model'] as String,
      effort: json['effort'] as String?,
      reason: json['reason'] as String? ?? '',
      confidence: (json['confidence'] as num?)?.toDouble(),
      fallback: json['fallback'] as bool? ?? false,
      note: json['note'] as String?,
      routerModel: json['routerModel'] as String?,
      latencyMs: (json['latencyMs'] as num?)?.toInt(),
    );

Map<String, dynamic> _$RoutingDecisionToJson(_RoutingDecision instance) =>
    <String, dynamic>{
      'kind': instance.kind,
      'tier': instance.tier,
      'provider': _$ProviderKindEnumMap[instance.provider]!,
      'model': instance.model,
      'effort': instance.effort,
      'reason': instance.reason,
      'confidence': instance.confidence,
      'fallback': instance.fallback,
      'note': instance.note,
      'routerModel': instance.routerModel,
      'latencyMs': instance.latencyMs,
    };

const _$ProviderKindEnumMap = {
  ProviderKind.claudeCode: 'claudeCode',
  ProviderKind.codex: 'codex',
  ProviderKind.antigravity: 'antigravity',
  ProviderKind.grok: 'grok',
  ProviderKind.openCode: 'openCode',
  ProviderKind.lmStudio: 'lmStudio',
};
