import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:codefusion/features/conversation/provider_report_card.dart';
import 'package:codefusion/features/conversation/usage_chip.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signals/signals_flutter.dart';

/// A strip under the chat header showing the model and how much is used.
///
/// Closed, it is one readable line: "Claude · Claude Sonnet 5.6 ·
/// context 12% · 5h 33% · week 14%". Tap it to open it in place: this chat's
/// context with a bar, then every provider's account limits, read from the
/// Host when it opens. Whether it is open is remembered.
class ConversationUsagePanel extends StatefulWidget {
  const ConversationUsagePanel({
    super.key,
    required this.store,
    required this.conversation,
    this.maxOpenHeight = 420,
    this.now,
  });

  final WorkspaceStore store;
  final Conversation conversation;

  /// The open panel scrolls past this, so the chat keeps some room.
  final double maxOpenHeight;

  /// Test hook for the reset countdowns.
  final DateTime? now;

  static const openPreference = 'usagePanelOpen';

  @override
  State<ConversationUsagePanel> createState() => _ConversationUsagePanelState();
}

class _ConversationUsagePanelState extends State<ConversationUsagePanel> {
  bool _open = false;
  List<ProviderUsageReport>? _reports;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final open = prefs.getBool(ConversationUsagePanel.openPreference);
      if (open == true && mounted) {
        setState(() => _open = true);
        await _load();
      }
    } catch (_) {}
  }

  Future<void> _toggle() async {
    final open = !_open;
    setState(() => _open = open);
    if (open && _reports == null && !_loading) await _load();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(ConversationUsagePanel.openPreference, open);
    } catch (_) {}
  }

  /// Keeps the cards up while reading again; a thin bar shows the refresh.
  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final reports = await widget.store.client.providerUsage().timeout(
        const Duration(seconds: 30),
      );
      if (!mounted) return;
      setState(() {
        _reports = reports;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not read limits: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  UsageSnapshot? _usage() {
    final provider = widget.conversation.provider;
    if (provider == ProviderKind.lmStudio) return null;
    return widget.store.usage.forConversation(
      widget.conversation.id,
      withLimits: provider == ProviderKind.claudeCode,
    );
  }

  /// The picker's name for the chat's model, else what the provider
  /// reported, else that it runs the provider's default.
  String _model(UsageSnapshot? usage) {
    final conv = widget.conversation;
    final id = conv.model;
    for (final m
        in widget.store.modelsByProvider.value[conv.provider] ??
            conv.provider.fallbackModels) {
      if (m.id == id) return m.label;
    }
    return id ?? usage?.model ?? 'default model';
  }

  static String _summary(UsageSnapshot? usage) {
    if (usage == null) return '';
    final parts = <String>[];
    final ctx = usage.contextFraction;
    if (ctx != null) {
      parts.add('context ${(ctx * 100).round()}%');
    } else if (usage.contextTokens != null) {
      parts.add('${UsageChip.compact(usage.contextTokens!)} tokens');
    }
    if (usage.fiveHour != null) parts.add('5h ${usage.fiveHour!.percent}%');
    if (usage.sevenDay != null) parts.add('week ${usage.sevenDay!.percent}%');
    return parts.join(' · ');
  }

  static double _worst(UsageSnapshot? usage) => [
    usage?.contextFraction ?? 0,
    usage?.fiveHour?.utilization ?? 0,
    usage?.sevenDay?.utilization ?? 0,
  ].reduce((a, b) => a > b ? a : b);

  static Color _levelColor(ColorScheme scheme, double used, Color normal) =>
      used >= 0.9
      ? scheme.error
      : used >= 0.75
      ? scheme.tertiary
      : normal;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SignalBuilder(
      builder: (context) {
        final usage = _usage();
        final summary = _summary(usage);
        final color = _levelColor(
          scheme,
          _worst(usage),
          scheme.onSurfaceVariant,
        );
        final line = [
          widget.conversation.provider.displayName,
          _model(usage),
          if (summary.isNotEmpty) summary,
        ].join(' · ');
        return Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                key: const ValueKey('usage-panel-toggle'),
                onTap: _toggle,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                  child: Row(
                    children: [
                      Icon(Icons.data_usage, size: 18, color: color),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          line,
                          key: const ValueKey('usage-panel-summary'),
                          style: TextStyle(fontSize: 13, color: color),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(
                        _open ? Icons.expand_less : Icons.expand_more,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                        semanticLabel: _open
                            ? 'Hide usage limits'
                            : 'Show usage limits',
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 180),
                alignment: Alignment.topCenter,
                child: _open
                    ? ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: widget.maxOpenHeight,
                        ),
                        child: _details(context, usage),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _details(BuildContext context, UsageSnapshot? usage) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final now = widget.now ?? DateTime.now().toUtc();
    final reports = _reports;
    final seen = widget.store.usage.limits.value;
    return ListView(
      key: const ValueKey('usage-panel-details'),
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      children: [
        _ContextRow(usage: usage),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text('Account limits', style: theme.textTheme.titleSmall),
            ),
            IconButton(
              tooltip: 'Refresh limits',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.refresh, size: 18),
              onPressed: _loading ? null : _load,
            ),
          ],
        ),
        // Always takes its 2px, so a refresh doesn't shift the cards.
        SizedBox(
          height: 2,
          child: _loading ? const LinearProgressIndicator() : null,
        ),
        const SizedBox(height: 8),
        if (_error != null)
          Text(_error!, style: muted)
        else if (reports == null)
          Text('Checking AI limits…', style: muted)
        else
          LayoutBuilder(
            builder: (context, box) {
              // Side by side when there is room (desktop), stacked on a
              // phone.
              final width = box.maxWidth >= 760
                  ? (box.maxWidth - 12) / 2
                  : box.maxWidth;
              return Wrap(
                spacing: 12,
                children: [
                  for (final r in reports)
                    SizedBox(
                      width: width,
                      child: ProviderReportCard(
                        report: withSessionLimits(r, seen),
                        now: now,
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

/// This chat's context: "12k of 200k tokens" over a bar.
class _ContextRow extends StatelessWidget {
  const _ContextRow({required this.usage});

  final UsageSnapshot? usage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = usage?.contextTokens;
    final size = usage?.contextWindow;
    final fraction = usage?.contextFraction;
    final text = tokens != null && size != null
        ? '${UsageChip.compact(tokens)} of ${UsageChip.compact(size)} tokens'
        : tokens != null
        ? '${UsageChip.compact(tokens)} tokens'
        : 'Not known yet: shows after the next reply';
    final color = _ConversationUsagePanelState._levelColor(
      scheme,
      fraction ?? 0,
      scheme.primary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'This chat\'s context',
                style: theme.textTheme.titleSmall,
              ),
            ),
            Text(text, style: TextStyle(fontSize: 12, color: color)),
          ],
        ),
        if (fraction != null) ...[
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: fraction.clamp(0, 1).toDouble(),
            color: color,
            backgroundColor: scheme.surfaceContainerHighest,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
          ),
        ],
      ],
    );
  }
}
