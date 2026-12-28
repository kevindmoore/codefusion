import 'package:codefusion_host/src/usage/provider_usage_service.dart';
import 'package:core/core.dart';

/// Checks whether a provider/model is currently low on account limits so Auto
/// routing can switch to an alternative with headroom.
///
/// Live CLI probes (Codex, Antigravity) are cached for [cacheTtl] so routing
/// doesn't spawn a subprocess on every turn; Claude limits are read from the
/// local file updated on every Claude reply. Any window whose `resetsAt` is
/// already in the past is ignored.
class ProviderLimitChecker {
  ProviderLimitChecker({
    ProviderUsageService? usage,
    Future<ProviderUsageReport> Function(ProviderKind provider)? readReport,
    this.lowThreshold = 0.90,
    this.cacheTtl = const Duration(minutes: 2),
    DateTime Function()? now,
  }) : _readReport =
           readReport ?? _defaultReader(usage ?? ProviderUsageService()),
       _now = now ?? DateTime.now;

  /// Utilization at or above which a model is considered too low on limits
  /// (default 90% used, i.e. ≤ 10% remaining).
  final double lowThreshold;

  /// How long a live usage report is reused before re-querying the CLI.
  final Duration cacheTtl;

  final Future<ProviderUsageReport> Function(ProviderKind provider) _readReport;
  final DateTime Function() _now;

  final Map<ProviderKind, ({ProviderUsageReport report, DateTime fetchedAt})>
  _cache = {};

  static Future<ProviderUsageReport> Function(ProviderKind) _defaultReader(
    ProviderUsageService usage,
  ) =>
      (provider) => switch (provider) {
        ProviderKind.claudeCode => usage.claude(),
        ProviderKind.codex => usage.codex(),
        ProviderKind.antigravity => usage.antigravity(),
        // `grok usage` can't report the plan's limit without Grok's own
        // background service.
        ProviderKind.grok ||
        ProviderKind.openCode ||
        ProviderKind.lmStudio => Future.value(
          ProviderUsageReport(provider: provider, label: provider.name),
        ),
      };

  /// Returns the highest active utilization (0..1) for [target] if it is at or
  /// above [lowThreshold], or `null` if the target has headroom or its limits
  /// cannot be determined.
  Future<double?> lowLimitUsed(RoutingTarget target) async {
    if (target.provider == ProviderKind.grok ||
        target.provider == ProviderKind.openCode ||
        target.provider == ProviderKind.lmStudio) {
      return null;
    }
    final report = await _reportFor(target.provider);
    if (report == null || report.limits.isEmpty) return null;

    final current = _now().toUtc();
    final active = [
      for (final l in report.limits)
        if (l.resetsAt == null || l.resetsAt!.toUtc().isAfter(current)) l,
    ];
    if (active.isEmpty) return null;

    final matching = _matchingLimits(active, target);
    if (matching.isEmpty) return null;

    var maxUsed = 0.0;
    for (final l in matching) {
      if (l.used > maxUsed) maxUsed = l.used;
    }
    return maxUsed >= lowThreshold ? maxUsed : null;
  }

  /// Clears cached reports (useful after config changes or in tests).
  void clearCache() => _cache.clear();

  Future<ProviderUsageReport?> _reportFor(ProviderKind provider) async {
    // Claude limits come from a tiny local file updated after each reply, so
    // read them fresh instead of caching stale numbers.
    if (provider != ProviderKind.claudeCode) {
      final cached = _cache[provider];
      if (cached != null && _now().difference(cached.fetchedAt) < cacheTtl) {
        return cached.report;
      }
    }
    try {
      final report = await _readReport(provider);
      if (provider != ProviderKind.claudeCode) {
        _cache[provider] = (report: report, fetchedAt: _now());
      }
      return report;
    } catch (_) {
      return null;
    }
  }

  /// Filters [limits] to those that apply to [target]. Providers like
  /// Antigravity and Codex may group limits by model family ("Gemini models",
  /// "Claude models"); if any grouped limits match the target's model family,
  /// those are used together with any ungrouped account-wide limits.
  static List<ProviderLimit> _matchingLimits(
    List<ProviderLimit> limits,
    RoutingTarget target,
  ) {
    final ungrouped = [
      for (final l in limits)
        if (l.group == null) l,
    ];
    final grouped = [
      for (final l in limits)
        if (l.group != null) l,
    ];
    if (grouped.isEmpty) return ungrouped;

    final family = _modelFamily(target.model);
    final matched = [
      for (final l in grouped)
        if (_groupMatches(l.group!, target.model, family)) l,
    ];
    if (matched.isNotEmpty) return [...ungrouped, ...matched];
    return ungrouped;
  }

  static String? _modelFamily(String model) {
    final m = model.toLowerCase();
    if (m.contains('gemini')) return 'gemini';
    if (m.contains('claude') ||
        m.contains('opus') ||
        m.contains('sonnet') ||
        m.contains('haiku') ||
        m.contains('fable')) {
      return 'claude';
    }
    if (m.contains('gpt') || m.contains('codex')) return 'gpt';
    return null;
  }

  static bool _groupMatches(String group, String model, String? family) {
    final g = group.toLowerCase();
    final m = model.toLowerCase();
    if (g.contains(m) || m.contains(g)) return true;
    if (family != null && g.contains(family)) return true;
    return false;
  }
}
