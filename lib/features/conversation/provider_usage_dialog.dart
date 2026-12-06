import 'dart:async';

import 'package:codefusion/features/conversation/usage_chip.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

/// Shows how much of each provider's account is used: Claude, Codex and
/// Antigravity, each limit with a bar and when it resets.
///
/// Reading the limits can take a few seconds (the Host asks each provider).
/// A small progress dialog shows meanwhile, and the limits dialog opens
/// once they are in, at its final size, instead of opening empty and tall
/// and then shrinking.
Future<void> showProviderUsageDialog(
  BuildContext context,
  WorkspaceStore store,
) async {
  final navigator = Navigator.of(context);
  var waiting = true;
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _CheckingLimits(),
    ).then((_) => waiting = false),
  );

  List<ProviderUsageReport>? reports;
  String? error;
  try {
    reports = await store.client.providerUsage().timeout(
      const Duration(seconds: 30),
    );
  } catch (e) {
    error = 'Could not read usage: $e';
  }

  // Back pressed while waiting: the user no longer wants the limits.
  if (!waiting || !navigator.mounted) return;
  navigator.pop();
  await showDialog<void>(
    context: navigator.context,
    builder: (_) => ProviderUsageDialog(
      store: store,
      initialReports: reports,
      initialError: error,
    ),
  );
}

class _CheckingLimits extends StatelessWidget {
  const _CheckingLimits();

  @override
  Widget build(BuildContext context) {
    return const Dialog(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(width: 16),
            Text('Checking AI limits…'),
          ],
        ),
      ),
    );
  }
}

class ProviderUsageDialog extends StatefulWidget {
  const ProviderUsageDialog({
    super.key,
    required this.store,
    this.initialReports,
    this.initialError,
    this.now,
  });

  final WorkspaceStore store;

  /// Already-read limits; the dialog reads them itself when both are null.
  final List<ProviderUsageReport>? initialReports;
  final String? initialError;

  /// Test hook for the reset countdowns.
  final DateTime? now;

  @override
  State<ProviderUsageDialog> createState() => _ProviderUsageDialogState();
}

class _ProviderUsageDialogState extends State<ProviderUsageDialog> {
  List<ProviderUsageReport>? _reports;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialReports;
    if (initial != null) {
      _reports = [for (final r in initial) _withApp(r)];
    } else if (widget.initialError != null) {
      _error = widget.initialError;
    } else {
      _load();
    }
  }

  /// Keeps what is shown while reading again, so the dialog doesn't jump
  /// in size; a thin bar at the top shows the refresh.
  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final reports = await widget.store.client.providerUsage();
      if (!mounted) return;
      setState(() {
        _reports = [for (final r in reports) _withApp(r)];
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not read usage: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Claude's limits the app has seen this session, when the Host has none
  /// saved yet (it keeps them from its next Claude reply on).
  ProviderUsageReport _withApp(ProviderUsageReport r) {
    final seen = widget.store.usage.limits.value;
    if (r.provider != ProviderKind.claudeCode ||
        r.limits.isNotEmpty ||
        seen == null) {
      return r;
    }
    final limits = [
      if (seen.fiveHour case final w?)
        ProviderLimit(
          name: '5-hour',
          used: w.utilization,
          resetsAt: w.resetsAt,
        ),
      if (seen.sevenDay case final w?)
        ProviderLimit(
          name: 'Weekly',
          used: w.utilization,
          resetsAt: w.resetsAt,
        ),
    ];
    if (limits.isEmpty) return r;
    return ProviderUsageReport(
      provider: r.provider,
      label: r.label,
      limits: limits,
      note: r.note,
    );
  }

  @override
  Widget build(BuildContext context) {
    final reports = _reports;
    return AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Usage limits')),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Always takes its 2px, so starting a refresh doesn't shift
            // the content.
            SizedBox(
              height: 2,
              child: _loading ? const LinearProgressIndicator() : null,
            ),
            const SizedBox(height: 8),
            if (_error != null)
              Text(_error!)
            else if (reports == null)
              // Only when opened without limits read up front.
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Checking AI limits…'),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final r in reports)
                      _ReportCard(
                        report: r,
                        now: widget.now ?? DateTime.now().toUtc(),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, required this.now});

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
