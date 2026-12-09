import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

export 'conversation_usage_chip.dart';

/// A small readout of how much of the model is used: the context fill and,
/// when the provider reports them, the subscription limits.
/// "ctx 2% · 5h 33% · wk 14%". Hover for sizes and reset times.
class UsageChip extends StatelessWidget {
  const UsageChip({super.key, required this.usage, this.now});

  final UsageSnapshot usage;

  /// Test hook for the reset countdown.
  final DateTime? now;

  static const _warn = 0.75;
  static const _critical = 0.90;

  /// "12k", "1.2M", "845".
  static String compact(int tokens) {
    if (tokens >= 1000000) {
      final m = tokens / 1000000;
      return '${m >= 10 ? m.round() : m.toStringAsFixed(1)}M';
    }
    if (tokens >= 1000) {
      final k = tokens / 1000;
      return '${k >= 10 ? k.round() : k.toStringAsFixed(1)}k';
    }
    return '$tokens';
  }

  /// "resets in 2h 10m" / "resets in 3d 4h" / "resets now".
  static String resetIn(DateTime resetsAt, DateTime now) {
    final left = resetsAt.difference(now);
    if (left.inMinutes <= 0) return 'resets now';
    if (left.inDays >= 1) {
      return 'resets in ${left.inDays}d ${left.inHours % 24}h';
    }
    if (left.inHours >= 1) {
      return 'resets in ${left.inHours}h ${left.inMinutes % 60}m';
    }
    return 'resets in ${left.inMinutes}m';
  }

  double get _worst => [
    usage.contextFraction ?? 0,
    usage.fiveHour?.utilization ?? 0,
    usage.sevenDay?.utilization ?? 0,
  ].reduce((a, b) => a > b ? a : b);

  String get _label {
    final parts = <String>[];
    final ctx = usage.contextFraction;
    if (ctx != null) {
      parts.add('ctx ${(ctx * 100).round()}%');
    } else if (usage.contextTokens != null) {
      parts.add('${compact(usage.contextTokens!)} tokens');
    }
    if (usage.fiveHour != null) parts.add('5h ${usage.fiveHour!.percent}%');
    if (usage.sevenDay != null) parts.add('wk ${usage.sevenDay!.percent}%');
    return parts.join(' · ');
  }

  String _tooltip(DateTime at) {
    final lines = <String>[];
    final tokens = usage.contextTokens;
    final size = usage.contextWindow;
    if (tokens != null && size != null) {
      lines.add(
        'Context: ${compact(tokens)} of ${compact(size)} tokens used'
        '${usage.model != null ? ' (${usage.model})' : ''}',
      );
    } else if (tokens != null) {
      lines.add('Context: ${compact(tokens)} tokens in this chat');
    }
    void window(String name, UsageWindow? w) {
      if (w == null) return;
      final reset = w.resetsAt == null ? '' : ', ${resetIn(w.resetsAt!, at)}';
      lines.add('$name: ${w.percent}% used$reset');
    }

    // Only Claude reports these per reply, so they are always Claude's.
    window('Claude 5-hour limit', usage.fiveHour);
    window('Claude weekly limit', usage.sevenDay);
    lines.add('Click for every provider\'s limits');
    return lines.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    if (usage.isEmpty || _label.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final worst = _worst;
    final color = worst >= _critical
        ? scheme.error
        : worst >= _warn
        ? scheme.tertiary
        : scheme.onSurfaceVariant;
    return Tooltip(
      message: _tooltip(now ?? DateTime.now().toUtc()),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: color.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.data_usage, size: 13, color: color),
            const SizedBox(width: 4),
            Text(_label, style: TextStyle(fontSize: 11, color: color)),
          ],
        ),
      ),
    );
  }
}
