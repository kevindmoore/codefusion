import 'dart:async';

import 'package:codefusion/features/conversation/auto_router_status.dart';
import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// Provider, model and effort pickers for a conversation, drawn as compact
/// pills that sit in the composer bar.
class ConversationModelPicker extends StatelessWidget {
  const ConversationModelPicker({
    super.key,
    required this.store,
    required this.conversation,
  });

  final WorkspaceStore store;
  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    final conv = conversation;
    final models =
        store.modelsByProvider.value[conv.provider] ??
        conv.provider.fallbackModels;
    // Auto sits with the providers: the Host's router picks the provider,
    // model and effort for each turn and announces the choice in the
    // conversation before the turn runs. The model and effort pills are
    // hidden while Auto is on.
    final isAuto = conv.model == RoutingDecision.autoModelId;
    final activeModelOption = models.firstWhere(
      (m) => m.id == conv.model,
      orElse: () => models.first,
    );
    final levels = activeModelOption.levels;
    final activeLevel = isAuto || levels.isEmpty
        ? null
        : (conv.effort != null && levels.contains(conv.effort))
        ? conv.effort!
        : (levels.contains('medium') ? 'medium' : levels.first);

    // Auto is offered only when the Host's router can run (Claude Code
    // installed for the Claude router, a configured local server
    // otherwise). A conversation already on Auto keeps the entry, marked.
    final auto = AutoRouterStatus.of(store);
    return SignalBuilder(
      builder: (context) {
        final offered = auto.offered;
        final providerPill = _PickerPill<String>(
          value: isAuto ? RoutingDecision.autoModelId : conv.provider.name,
          items: {
            if (offered || isAuto)
              RoutingDecision.autoModelId: offered
                  ? 'Auto'
                  : 'Auto (unavailable)',
            for (final p in ProviderKind.values) p.name: p.displayName,
          },
          onTap: () => unawaited(auto.refresh()),
          onChanged: (next) => _pickProvider(conv, next),
        );
        final reason = auto.reason;
        return _pills(
          isAuto: isAuto,
          providerPill: reason == null
              ? providerPill
              : Tooltip(message: reason, child: providerPill),
          models: models,
          activeModelOption: activeModelOption,
          levels: levels,
          activeLevel: activeLevel,
        );
      },
    );
  }

  Widget _pills({
    required bool isAuto,
    required Widget providerPill,
    required List<ModelOption> models,
    required ModelOption activeModelOption,
    required List<String> levels,
    required String? activeLevel,
  }) {
    final conv = conversation;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        providerPill,
        if (!isAuto)
          _PickerPill<String>(
            value: activeModelOption.id,
            items: {for (final m in models) m.id: m.label},
            onChanged: (nextModel) {
              final nextLevels = models
                  .firstWhere(
                    (m) => m.id == nextModel,
                    orElse: () => models.first,
                  )
                  .levels;
              final nextEffort =
                  (conv.effort != null && nextLevels.contains(conv.effort))
                  ? conv.effort
                  : (nextLevels.contains('medium')
                        ? 'medium'
                        : (nextLevels.isNotEmpty ? nextLevels.first : null));
              store.updateConversation(
                conv.copyWith(model: nextModel, effort: nextEffort),
              );
            },
          ),
        if (activeLevel != null)
          _PickerPill<String>(
            value: activeLevel,
            items: {for (final l in levels) l: formatEffortLabel(l)},
            onChanged: (nextLevel) =>
                store.updateConversation(conv.copyWith(effort: nextLevel)),
          ),
      ],
    );
  }

  /// [next] is `auto` or a [ProviderKind] name. Choosing a provider leaves
  /// Auto and uses that provider's default model.
  Future<void> _pickProvider(Conversation conv, String next) async {
    if (next == RoutingDecision.autoModelId) {
      await store.updateConversation(
        conv.copyWith(model: RoutingDecision.autoModelId, effort: null),
      );
      return;
    }
    final provider = ProviderKind.values.byName(next);
    final manual = conv.copyWith(model: null, effort: null);
    if (provider == conv.provider) {
      await store.updateConversation(manual);
    } else {
      await store.switchProvider(manual, provider);
    }
  }
}

class _PickerPill<T> extends StatelessWidget {
  const _PickerPill({
    required this.value,
    required this.items,
    required this.onChanged,
    this.onTap,
  });

  final T value;
  final Map<T, String> items;
  final ValueChanged<T> onChanged;

  /// Called when the menu opens.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 26,
      padding: const EdgeInsets.only(left: 10, right: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isDense: true,
          focusColor: Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          dropdownColor: scheme.surfaceContainerHigh,
          icon: Icon(
            Icons.expand_more,
            size: 16,
            color: scheme.onSurfaceVariant,
          ),
          style: TextStyle(fontSize: 12, color: scheme.onSurface),
          onTap: onTap,
          onChanged: (next) {
            if (next != null) onChanged(next);
          },
          selectedItemBuilder: (_) => [
            for (final entry in items.entries)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: 1.0,
                  child: Text(entry.value, overflow: TextOverflow.ellipsis),
                ),
              ),
          ],
          items: [
            for (final entry in items.entries)
              DropdownMenuItem<T>(value: entry.key, child: Text(entry.value)),
          ],
        ),
      ),
    );
  }
}
