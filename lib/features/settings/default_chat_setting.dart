import 'dart:async';

import 'package:codefusion/features/conversation/auto_router_status.dart';
import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// Picks the default provider, model and effort every new conversation starts
/// with. Leaving it on "Match current chat" preserves the existing behavior.
class DefaultChatSetting extends StatelessWidget {
  const DefaultChatSetting({super.key, required this.store});

  final WorkspaceStore store;

  static const _matchCurrentValue = '';

  @override
  Widget build(BuildContext context) {
    final auto = AutoRouterStatus.of(store);
    return SignalBuilder(
      builder: (context) {
        final pick = store.defaultChat.value;
        final isAuto = pick?.model == RoutingDecision.autoModelId;
        final offered = auto.offered;
        final providerValue = pick == null
            ? _matchCurrentValue
            : isAuto
            ? RoutingDecision.autoModelId
            : pick.provider.name;

        final providerItems = <String, String>{
          _matchCurrentValue: 'Match current chat',
          if (offered || isAuto)
            RoutingDecision.autoModelId: offered
                ? 'Auto'
                : 'Auto (unavailable)',
          for (final p in ProviderKind.values) p.name: p.displayName,
        };

        final models = pick == null || isAuto
            ? const <ModelOption>[]
            : _modelsFor(pick.provider, savedModel: pick.model);
        final activeModel = models.isEmpty
            ? null
            : models.firstWhere(
                (m) => m.id == pick!.model,
                orElse: () => models.first,
              );
        final levels = activeModel?.levels ?? const <String>[];
        final activeEffort = levels.isEmpty
            ? null
            : (pick?.effort != null && levels.contains(pick!.effort))
            ? pick.effort!
            : _defaultEffort(levels);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              key: ValueKey('default-provider-$providerValue'),
              initialValue: providerValue,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Default provider',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                for (final entry in providerItems.entries)
                  DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onTap: () => unawaited(auto.refresh()),
              onChanged: (next) {
                if (next == null || next == providerValue) return;
                unawaited(_selectProvider(next));
              },
            ),
            if (pick != null && !isAuto && activeModel != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<String>(
                      key: ValueKey(
                        'default-model-${pick.provider.name}-${activeModel.id}',
                      ),
                      initialValue: activeModel.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Default model',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: _modelItems(context, pick.provider, models),
                      onChanged: (nextModel) {
                        if (nextModel == null || nextModel == activeModel.id) {
                          return;
                        }
                        unawaited(_selectModel(pick, models, nextModel));
                      },
                    ),
                  ),
                  if (activeEffort != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(
                          'default-effort-${activeModel.id}-$activeEffort',
                        ),
                        initialValue: activeEffort,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Effort',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          for (final level in levels)
                            DropdownMenuItem(
                              value: level,
                              child: Text(
                                formatEffortLabel(level),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (nextEffort) {
                          if (nextEffort == null ||
                              nextEffort == activeEffort) {
                            return;
                          }
                          unawaited(
                            store.setDefaultChat(pick.withEffort(nextEffort)),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  List<ModelOption> _modelsFor(ProviderKind provider, {String? savedModel}) =>
      provider.modelsToOffer(
        store.modelsByProvider.value[provider],
        saved: savedModel,
      );

  /// The current models, then the earlier ones under a heading.
  List<DropdownMenuItem<String>> _modelItems(
    BuildContext context,
    ProviderKind provider,
    List<ModelOption> models,
  ) {
    final (:current, :earlier) = provider.splitEarlier(models);
    DropdownMenuItem<String> item(ModelOption m) => DropdownMenuItem(
      value: m.id,
      child: Text(m.label, overflow: TextOverflow.ellipsis),
    );
    return [
      for (final m in current) item(m),
      if (earlier.isNotEmpty)
        DropdownMenuItem(
          value: '',
          enabled: false,
          child: Text(
            'Earlier models',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      for (final m in earlier) item(m),
    ];
  }

  String? _defaultEffort(List<String> levels) {
    if (levels.isEmpty) return null;
    return levels.contains('medium') ? 'medium' : levels.first;
  }

  Future<void> _selectProvider(String next) async {
    if (next == _matchCurrentValue) {
      await store.setDefaultChat(null);
      return;
    }
    if (next == RoutingDecision.autoModelId) {
      await store.setDefaultChat(
        const ChatDefault(
          provider: ProviderKind.claudeCode,
          model: RoutingDecision.autoModelId,
        ),
      );
      return;
    }
    final provider = ProviderKind.values.byName(next);
    final models = _modelsFor(provider);
    final first = models.first;
    await store.setDefaultChat(
      ChatDefault(
        provider: provider,
        model: first.id,
        effort: _defaultEffort(first.levels),
      ),
    );
  }

  Future<void> _selectModel(
    ChatDefault current,
    List<ModelOption> models,
    String nextModel,
  ) async {
    final option = models.firstWhere(
      (m) => m.id == nextModel,
      orElse: () => models.first,
    );
    final nextEffort =
        (current.effort != null && option.levels.contains(current.effort))
        ? current.effort
        : _defaultEffort(option.levels);
    await store.setDefaultChat(
      ChatDefault(
        provider: current.provider,
        model: nextModel,
        effort: nextEffort,
      ),
    );
  }
}
