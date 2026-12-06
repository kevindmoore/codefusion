import 'package:codefusion/features/conversation/provider_usage_dialog.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// The [UsageChip] for one conversation, kept current as usage events
/// arrive. Shown for the providers that report usage: Claude Code (context
/// and subscription limits), Codex (context) and the ACP agents such as
/// Gemini (context, when they send it). Clicking it opens the usage pop-up
/// for every provider; before any usage is known it is just an icon.
class ConversationUsageChip extends StatelessWidget {
  const ConversationUsageChip({
    super.key,
    required this.store,
    required this.conversation,
  });

  final WorkspaceStore store;
  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final provider = conversation.provider;
        final usage = provider == ProviderKind.lmStudio
            ? null
            : store.usage.forConversation(
                conversation.id,
                withLimits: provider == ProviderKind.claudeCode,
              );
        void open() => showProviderUsageDialog(context, store);
        final known = usage != null && !usage.isEmpty;
        final muted = Theme.of(context).colorScheme.onSurfaceVariant;
        // The circle alone didn't say what it was; the caption does.
        return InkWell(
          key: const ValueKey('usage-limits-button'),
          borderRadius: BorderRadius.circular(12),
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (known)
                  UsageChip(usage: usage)
                else
                  Tooltip(
                    message: 'AI usage limits',
                    child: Icon(Icons.data_usage, size: 16, color: muted),
                  ),
                const SizedBox(height: 2),
                // About as wide as the old icon button, so the header on a
                // phone doesn't spill onto another line; it shrinks a bit
                // rather than grow wider.
                SizedBox(
                  width: known ? null : 40,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'AI limits',
                      style: TextStyle(fontSize: 9.5, color: muted),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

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
