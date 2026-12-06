import 'package:core/core.dart';

/// Turns each provider's own usage output into a [ProviderUsageReport].
class ProviderUsageParsers {
  const ProviderUsageParsers._();

  /// The result of Codex's `account/rateLimits/read` (`codex app-server`).
  static ProviderUsageReport codex(Map<String, Object?> result) {
    // One set per limit id (models with their own limits); older versions
    // only send `rateLimits`.
    final byId = result['rateLimitsByLimitId'];
    final single = result['rateLimits'];
    final sets = <Map<String, Object?>>[
      if (byId is Map && byId.isNotEmpty)
        for (final v in byId.values.whereType<Map>()) v.cast<String, Object?>()
      else if (single is Map)
        single.cast<String, Object?>(),
    ];
    final limits = <ProviderLimit>[];
    String? plan;
    for (final set in sets) {
      plan ??= set['planType'] as String?;
      final id = set['limitId'] as String?;
      final group = id == null || id == 'codex'
          ? null
          : (set['limitName'] as String? ?? id);
      for (final key in const ['primary', 'secondary']) {
        final w = set[key];
        if (w is! Map) continue;
        final used = w['usedPercent'];
        if (used is! num) continue;
        final resets = w['resetsAt'];
        limits.add(
          ProviderLimit(
            name: windowName(w['windowDurationMins']),
            group: group,
            used: used / 100,
            resetsAt: resets is int
                ? DateTime.fromMillisecondsSinceEpoch(
                    resets * 1000,
                    isUtc: true,
                  )
                : null,
          ),
        );
      }
    }
    final credits = result['rateLimitResetCredits'];
    final free = credits is Map ? credits['availableCount'] : null;
    return ProviderUsageReport(
      provider: ProviderKind.codex,
      label: 'Codex',
      limits: limits,
      plan: plan,
      note: free is int && free > 0
          ? '$free free limit reset${free == 1 ? '' : 's'} available'
          : null,
      error: limits.isEmpty ? 'Codex reported no limits' : null,
      asOf: DateTime.now().toUtc(),
    );
  }

  /// `agy usage --json`.
  static ProviderUsageReport antigravity(Map<String, Object?> json) {
    final command = json['command'];
    final data = command is Map ? command['data'] : null;
    final groups = data is Map ? data['groups'] : null;
    final limits = <ProviderLimit>[];
    if (groups is List) {
      for (final g in groups) {
        if (g is! Map) continue;
        final buckets = g['buckets'];
        if (buckets is! List) continue;
        for (final b in buckets) {
          if (b is! Map) continue;
          final remaining = b['remaining_fraction'];
          if (remaining is! num) continue;
          final reset = DateTime.tryParse(b['reset_time'] as String? ?? '');
          limits.add(
            ProviderLimit(
              name: switch (b['window']) {
                '5h' => '5-hour',
                'weekly' => 'Weekly',
                final w => '$w',
              },
              group: g['name'] as String?,
              used: (1 - remaining).clamp(0, 1).toDouble(),
              // An unused window reports the epoch: nothing to reset.
              resetsAt: reset == null || reset.year < 2000 ? null : reset,
            ),
          );
        }
      }
    }
    return ProviderUsageReport(
      provider: ProviderKind.antigravity,
      label: 'Antigravity',
      limits: limits,
      note: data is Map ? data['description'] as String? : null,
      error: limits.isEmpty ? 'Antigravity reported no limits' : null,
      asOf: DateTime.now().toUtc(),
    );
  }

  /// The last limits Claude Code sent, saved at [savedAt].
  static ProviderUsageReport claude(UsageSnapshot? last, DateTime? savedAt) {
    final limits = <ProviderLimit>[
      if (last?.fiveHour case final w?)
        ProviderLimit(
          name: '5-hour',
          used: w.utilization,
          resetsAt: w.resetsAt,
        ),
      if (last?.sevenDay case final w?)
        ProviderLimit(
          name: 'Weekly',
          used: w.utilization,
          resetsAt: w.resetsAt,
        ),
    ];
    return ProviderUsageReport(
      provider: ProviderKind.claudeCode,
      label: 'Claude',
      limits: limits,
      note:
          'Claude reports its limits with each reply, so these are from '
          'the last Claude reply.',
      error: limits.isEmpty
          ? 'Not known yet: send a message in a Claude chat.'
          : null,
      asOf: savedAt,
    );
  }

  /// "5-hour" for 300 minutes, "Weekly" for 10080, else hours or days.
  static String windowName(Object? minutes) {
    if (minutes is! int || minutes <= 0) return 'Limit';
    if (minutes == 300) return '5-hour';
    if (minutes == 10080) return 'Weekly';
    if (minutes % 1440 == 0) return '${minutes ~/ 1440}-day';
    if (minutes % 60 == 0) return '${minutes ~/ 60}-hour';
    return '$minutes-minute';
  }
}
