import 'package:material_ui/material_ui.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:signals/signals_flutter.dart';

class WorkspacePanelDescriptor {
  const WorkspacePanelDescriptor({
    required this.id,
    required this.title,
    required this.icon,
    required this.builder,
  });

  final String id;
  final String title;
  final IconData icon;
  final WidgetBuilder builder;
}

sealed class DockNode {
  const DockNode();

  Map<String, Object?> toJson();

  factory DockNode.fromJson(Map<String, Object?> json) {
    final type = json['type'] as String;
    if (type == 'tabs') {
      return DockTabs(
        panelIds: (json['panelIds'] as List).cast<String>(),
        activeIndex: (json['activeIndex'] as int?) ?? 0,
      );
    }
    return DockSplit(
      axis: json['axis'] == 'vertical' ? Axis.vertical : Axis.horizontal,
      weights: (json['weights'] as List)
          .map((e) => (e as num).toDouble())
          .toList(),
      children: (json['children'] as List)
          .map((e) => DockNode.fromJson((e as Map).cast<String, Object?>()))
          .toList(),
    );
  }
}

class DockTabs extends DockNode {
  const DockTabs({required this.panelIds, this.activeIndex = 0});

  final List<String> panelIds;
  final int activeIndex;

  @override
  Map<String, Object?> toJson() => {
    'type': 'tabs',
    'panelIds': panelIds,
    'activeIndex': activeIndex,
  };
}

class DockSplit extends DockNode {
  const DockSplit({
    required this.axis,
    required this.weights,
    required this.children,
  });

  final Axis axis;
  final List<double> weights;
  final List<DockNode> children;

  @override
  Map<String, Object?> toJson() => {
    'type': 'split',
    'axis': axis == Axis.vertical ? 'vertical' : 'horizontal',
    'weights': weights,
    'children': children.map((c) => c.toJson()).toList(),
  };
}

class DockingWorkspace extends StatelessWidget {
  const DockingWorkspace({
    super.key,
    required this.layoutSignal,
    required this.maximizedPanelId,
    required this.registry,
    this.onLayoutChanged,
  });

  final Signal<DockNode> layoutSignal;
  final Signal<String?> maximizedPanelId;
  final Map<String, WorkspacePanelDescriptor> registry;
  final ValueChanged<DockNode>? onLayoutChanged;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final maxId = maximizedPanelId.value;
        if (maxId != null && registry.containsKey(maxId)) {
          final desc = registry[maxId]!;
          return Column(
            children: [
              _HeaderBar(
                descriptors: [desc],
                activeIndex: 0,
                isMaximized: true,
                onSelect: (_) {},
                onToggleMaximize: () => maximizedPanelId.value = null,
              ),
              Expanded(child: desc.builder(context)),
            ],
          );
        }
        return _buildNode(context, layoutSignal.value);
      },
    );
  }

  Widget _buildNode(BuildContext context, DockNode node) {
    switch (node) {
      case DockTabs(:final panelIds, :final activeIndex):
        final safeIds = panelIds.where(registry.containsKey).toList();
        if (safeIds.isEmpty) {
          return const Center(child: Text('Empty dock'));
        }
        final idx = activeIndex.clamp(0, safeIds.length - 1);
        final activeDesc = registry[safeIds[idx]]!;
        return DragTarget<String>(
          onWillAcceptWithDetails: (details) =>
              registry.containsKey(details.data) &&
              !safeIds.contains(details.data),
          onAcceptWithDetails: (details) {
            _movePanelToDock(details.data, node);
          },
          builder: (context, candidateData, rejectedData) {
            final isDropTarget = candidateData.isNotEmpty;
            return DecoratedBox(
              decoration: BoxDecoration(
                border: isDropTarget
                    ? Border.all(
                        color: Theme.of(context).colorScheme.primary,
                        width: 2,
                      )
                    : null,
              ),
              child: Column(
                children: [
                  _HeaderBar(
                    descriptors: safeIds.map((id) => registry[id]!).toList(),
                    activeIndex: idx,
                    isMaximized: false,
                    onSelect: (newIdx) => _updateLayout(
                      _replaceNode(
                        layoutSignal.value,
                        node,
                        DockTabs(panelIds: safeIds, activeIndex: newIdx),
                      ),
                    ),
                    onToggleMaximize: () =>
                        maximizedPanelId.value = activeDesc.id,
                    onClosePanel: safeIds.length > 1
                        ? () {
                            final updated = [...safeIds]..removeAt(idx);
                            _updateLayout(
                              _replaceNode(
                                layoutSignal.value,
                                node,
                                DockTabs(panelIds: updated, activeIndex: 0),
                              ),
                            );
                          }
                        : null,
                    onSplit: (axis) {
                      if (safeIds.length <= 1) return;
                      final remaining = [...safeIds]..removeAt(idx);
                      _updateLayout(
                        _replaceNode(
                          layoutSignal.value,
                          node,
                          DockSplit(
                            axis: axis,
                            weights: const [0.5, 0.5],
                            children: [
                              DockTabs(panelIds: remaining, activeIndex: 0),
                              DockTabs(
                                panelIds: [activeDesc.id],
                                activeIndex: 0,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  Expanded(child: activeDesc.builder(context)),
                ],
              ),
            );
          },
        );

      case DockSplit(:final axis, :final weights, :final children):
        final controller = MultiSplitViewController(
          areas: List.generate(children.length, (i) {
            final flex = i < weights.length ? weights[i] : 1.0;
            return Area(flex: flex, min: 0.12);
          }),
        );
        return MultiSplitView(
          axis: axis,
          controller: controller,
          dividerBuilder:
              (axis, index, resizable, dragging, highlighted, themeData) {
                return Container(
                  color: dragging || highlighted
                      ? Theme.of(context).colorScheme.primary
                            .withValues(alpha: 0.5)
                      : Theme.of(context).dividerColor,
                );
              },
          builder: (context, area) {
            final i = controller.areas.indexOf(area);
            if (i < 0 || i >= children.length) return const SizedBox.shrink();
            return _buildNode(context, children[i]);
          },
        );
    }
  }

  void _updateLayout(DockNode next) {
    layoutSignal.value = next;
    onLayoutChanged?.call(next);
  }

  void _movePanelToDock(String panelId, DockTabs targetDock) {
    DockNode? walk(DockNode current) {
      if (current is DockTabs) {
        if (identical(current, targetDock)) {
          final nextIds = [...current.panelIds, panelId];
          return DockTabs(panelIds: nextIds, activeIndex: nextIds.length - 1);
        }
        final remaining = current.panelIds
            .where((id) => id != panelId)
            .toList();
        if (remaining.isEmpty) return null;
        return DockTabs(
          panelIds: remaining,
          activeIndex: current.activeIndex.clamp(0, remaining.length - 1),
        );
      }
      if (current is DockSplit) {
        final nextChildren = <DockNode>[];
        final nextWeights = <double>[];
        for (var i = 0; i < current.children.length; i++) {
          final updatedChild = walk(current.children[i]);
          if (updatedChild != null) {
            nextChildren.add(updatedChild);
            nextWeights.add(
              i < current.weights.length ? current.weights[i] : 1.0,
            );
          }
        }
        if (nextChildren.isEmpty) return null;
        if (nextChildren.length == 1) return nextChildren.first;
        return DockSplit(
          axis: current.axis,
          weights: nextWeights,
          children: nextChildren,
        );
      }
      return current;
    }

    final updated = walk(layoutSignal.value);
    if (updated != null) {
      _updateLayout(updated);
    }
  }

  DockNode _replaceNode(
    DockNode current,
    DockNode target,
    DockNode replacement,
  ) {
    if (identical(current, target)) return replacement;
    if (current is DockSplit) {
      return DockSplit(
        axis: current.axis,
        weights: current.weights,
        children: current.children
            .map((c) => _replaceNode(c, target, replacement))
            .toList(),
      );
    }
    return current;
  }
}

class _HeaderBar extends StatelessWidget {
  const _HeaderBar({
    required this.descriptors,
    required this.activeIndex,
    required this.isMaximized,
    required this.onSelect,
    required this.onToggleMaximize,
    this.onClosePanel,
    this.onSplit,
  });

  final List<WorkspacePanelDescriptor> descriptors;
  final int activeIndex;
  final bool isMaximized;
  final ValueChanged<int> onSelect;
  final VoidCallback onToggleMaximize;
  final VoidCallback? onClosePanel;
  final ValueChanged<Axis>? onSplit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 34,
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: descriptors.length,
              separatorBuilder: (_, _) => const SizedBox(width: 4),
              itemBuilder: (context, i) {
                final d = descriptors[i];
                final active = i == activeIndex;
                final tabContent = InkWell(
                  onTap: () => onSelect(i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: active ? scheme.primary : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(d.icon, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          d.title,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: active
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
                return Draggable<String>(
                  data: d.id,
                  feedback: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Text(
                        d.title,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  child: tabContent,
                );
              },
            ),
          ),
          if (onSplit != null && descriptors.length > 1) ...[
            IconButton(
              icon: const Icon(Icons.vertical_split, size: 14),
              tooltip: 'Split Right',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
              onPressed: () => onSplit!(Axis.horizontal),
            ),
            IconButton(
              icon: const Icon(Icons.horizontal_split, size: 14),
              tooltip: 'Split Down',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
              onPressed: () => onSplit!(Axis.vertical),
            ),
          ],
          if (onClosePanel != null)
            IconButton(
              icon: const Icon(Icons.close, size: 14),
              tooltip: 'Hide Tab',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
              onPressed: onClosePanel,
            ),
          IconButton(
            icon: Icon(
              isMaximized ? Icons.close_fullscreen : Icons.open_in_full,
              size: 14,
            ),
            tooltip: isMaximized ? 'Restore Panel' : 'Maximize Panel',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            onPressed: onToggleMaximize,
          ),
        ],
      ),
    );
  }
}
