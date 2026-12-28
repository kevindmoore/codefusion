import 'package:core/src/models/conversation.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'routing_decision.freezed.dart';
part 'routing_decision.g.dart';

/// The provider and model Auto mode picked for one turn, and why. Shown to
/// the user before the turn runs and stored as a `routing` message in the
/// conversation.
@freezed
abstract class RoutingDecision with _$RoutingDecision {
  const RoutingDecision._();

  /// The conversation `model` value that turns Auto mode on.
  static const autoModelId = 'auto';

  const factory RoutingDecision({
    /// question | mechanical | build | debug | design
    required String kind,

    /// 1 (trivial) to 4 (broad or architectural).
    required int tier,

    /// The provider the turn runs on.
    @Default(ProviderKind.claudeCode) ProviderKind provider,

    /// Provider model id the turn will run on, e.g. `opus`.
    required String model,

    /// Effort level passed to the provider, e.g. `high`; `null` for
    /// providers without effort levels.
    String? effort,
    @Default('') String reason,
    double? confidence,

    /// True when the router could not decide and a default was used.
    @Default(false) bool fallback,

    /// Why the router fell back or adjusted the pick, if it did.
    String? note,

    /// The router model that made the decision, when one did.
    String? routerModel,
    int? latencyMs,
  }) = _RoutingDecision;

  factory RoutingDecision.fromJson(Map<String, Object?> json) =>
      _$RoutingDecisionFromJson(json);

  static const _providerNames = {
    ProviderKind.claudeCode: 'Claude',
    ProviderKind.codex: 'Codex',
    ProviderKind.antigravity: 'Antigravity',
    ProviderKind.grok: 'Grok',
    ProviderKind.openCode: 'OpenCode',
    ProviderKind.lmStudio: 'LM Studio',
  };

  /// e.g. `Claude Opus`, `Codex gpt-6.2-sol`.
  String get targetLabel {
    final m = provider == ProviderKind.claudeCode && model.isNotEmpty
        ? '${model[0].toUpperCase()}${model.substring(1)}'
        : model;
    return '${_providerNames[provider]} $m';
  }

  /// One line for the conversation, e.g.
  /// `Auto → Claude Opus · high (build, tier 3): touches several layers`.
  String get summary {
    final head = fallback ? 'Auto (fallback)' : 'Auto';
    final why = fallback ? (note ?? 'router unavailable') : reason;
    final extra = !fallback && note != null ? ' [$note]' : '';
    final level = effort == null ? '' : ' · $effort';
    return '$head → $targetLabel$level ($kind, tier $tier)'
        '${why.isEmpty ? '' : ': $why'}$extra';
  }
}
