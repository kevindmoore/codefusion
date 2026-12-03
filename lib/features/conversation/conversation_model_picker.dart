import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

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
    final activeModelOption = models.firstWhere(
      (m) => m.id == conv.model,
      orElse: () => models.first,
    );
    final levels = activeModelOption.levels;
    final activeLevel = levels.isEmpty
        ? null
        : (conv.effort != null && levels.contains(conv.effort))
        ? conv.effort!
        : (levels.contains('medium') ? 'medium' : levels.first);

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _PickerPill<ProviderKind>(
          value: conv.provider,
          items: {for (final p in ProviderKind.values) p: p.displayName},
          onChanged: (next) => store.switchProvider(conv, next),
        ),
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
}

class _PickerPill<T> extends StatelessWidget {
  const _PickerPill({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final Map<T, String> items;
  final ValueChanged<T> onChanged;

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
