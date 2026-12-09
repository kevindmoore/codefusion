import 'package:codefusion/features/conversation/usage_chip.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Fills in Claude's limits the app has seen this session ([seen]) when the
/// Host has none saved yet (it keeps them from its next Claude reply on).
ProviderUsageReport withSessionLimits(
  ProviderUsageReport r,
  UsageSnapshot? seen,
) {
  if (r.provider != ProviderKind.claudeCode ||
      r.limits.isNotEmpty ||
      seen == null) {
    return r;
  }
  final limits = [
    if (seen.fiveHour case final w?)
      ProviderLimit(name: '5-hour', used: w.utilization, resetsAt: w.resetsAt),
    if (seen.sevenDay case final w?)
      ProviderLimit(name: 'Weekly', used: w.utilization, resetsAt: w.resetsAt),
  ];
  if (limits.isEmpty) return r;
  return ProviderUsageReport(
    provider: r.provider,
    label: r.label,
    limits: limits,
    note: r.note,
  );
}

/// One provider's account limits: its name and plan, then each limit with
/// a bar and when it resets.
class ProviderReportCard extends StatelessWidget {
  const ProviderReportCard({
    super.key,
    required this.report,
    required this.now,
  });

  final ProviderUsageReport report;
  final DateTime now;

  static String _ago(DateTime at, DateTime now) {
    final d = now.difference(at);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes}m ago';
    if (d.inDays < 1) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final asOf = report.asOf;
    final stale = report.provider == ProviderKind.claudeCode && asOf != null;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(report.label, style: theme.textTheme.titleMedium),
                if (report.plan != null) ...[
                  const SizedBox(width: 8),
                  Chip(
                    label: Text(report.plan!),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
                const Spacer(),
                if (stale) Text('as of ${_ago(asOf, now)}', style: muted),
              ],
            ),
            if (report.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(report.error!, style: muted),
              ),
            for (final l in report.limits) _LimitRow(limit: l, now: now),
            if (report.note != null && report.error == null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(report.note!, style: muted),
              ),
          ],
        ),
      ),
    );
  }
}

class _LimitRow extends StatelessWidget {
  const _LimitRow({required this.limit, required this.now});

  final ProviderLimit limit;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = limit.used >= 0.9
        ? scheme.error
        : limit.used >= 0.75
        ? scheme.tertiary
        : scheme.primary;
    final name = limit.group == null
        ? limit.name
        : '${limit.group} · ${limit.name}';
    final reset = limit.resetsAt == null
        ? ''
        : ' · ${UsageChip.resetIn(limit.resetsAt!, now)}';
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(name)),
              Text(
                '${limit.percent}% used$reset',
                style: TextStyle(fontSize: 12, color: color),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: limit.used.clamp(0, 1).toDouble(),
            color: color,
            backgroundColor: scheme.surfaceContainerHighest,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
          ),
        ],
      ),
    );
  }
}
