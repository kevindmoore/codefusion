import 'package:core/core.dart';

/// Maps a classified (kind, tier) to a provider, model and effort.
///
/// Cells come from [RoutingCells]: the defaults (Kevin's model guide,
/// 2026-12-03) with the user's saved edits applied on top.
class RoutingTable {
  RoutingTable([Map<String, List<String>> overrides = const {}])
    : cells = RoutingCells.effective(overrides);

  static const kinds = RoutingCells.kinds;

  /// kind -> four cells, tier 1 to tier 4. Always complete and valid.
  final Map<String, List<String>> cells;

  static const _fallbackToOpus = (
    provider: ProviderKind.claudeCode,
    model: 'opus',
    effort: 'xhigh',
  );

  /// Returns the cell for [kind]/[tier]. A Fable cell becomes Claude Opus at
  /// xhigh when Fable is off ([allowFable]) or today's cap is used up
  /// ([fableAvailable]); the returned note says which.
  ({RoutingTarget target, String? note}) resolve(
    String kind,
    int tier, {
    required bool allowFable,
    bool fableAvailable = true,
  }) {
    final row = cells[kind] ?? cells['build']!;
    final t = RoutingCells.parse(row[tier.clamp(1, 4) - 1])!;
    final isFable = t.provider == ProviderKind.claudeCode && t.model == 'fable';
    if (isFable && !allowFable) {
      return (target: _fallbackToOpus, note: 'Fable off, using Opus');
    }
    if (isFable && !fableAvailable) {
      return (
        target: _fallbackToOpus,
        note: 'Fable daily cap reached, using Opus',
      );
    }
    return (target: fitEffort(t), note: null);
  }

  /// Keeps the effort inside what each provider accepts: Antigravity stops at
  /// `high`, Grok at `xhigh`; OpenCode and LM Studio take none.
  static RoutingTarget fitEffort(RoutingTarget t) => switch (t.provider) {
    ProviderKind.antigravity => (
      provider: t.provider,
      model: t.model,
      effort: (t.effort == 'xhigh' || t.effort == 'max') ? 'high' : t.effort,
    ),
    ProviderKind.grok => (
      provider: t.provider,
      model: t.model,
      effort: t.effort == 'max' ? 'xhigh' : t.effort,
    ),
    ProviderKind.openCode || ProviderKind.lmStudio => (
      provider: t.provider,
      model: t.model,
      effort: null,
    ),
    _ => t,
  };
}
