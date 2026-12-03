import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/keyboard_safe_panel.dart';
import 'package:codefusion/features/workspace/dock_layout_ops.dart';
import 'package:codefusion/features/workspace/dock_panel_surface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:signals/signals_flutter.dart';

/// Smallest docked panel body while the on-screen keyboard is open.
const _keyboardMinPanelHeight = 320.0;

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
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.panelGap,
        0,
        AppTheme.panelGap,
        AppTheme.panelGap,
      ),
      child: SignalBuilder(
        builder: (context) {
          final maxId = maximizedPanelId.value;
          if (maxId != null && registry.containsKey(maxId)) {
            final desc = registry[maxId]!;
            return DockPanelSurface(
              child: Column(
                children: [
                  _HeaderBar(
                    descriptors: [desc],
                    activeIndex: 0,
                    isMaximized: true,
                    onSelect: (_) {},
                    onToggleMaximize: () => maximizedPanelId.value = null,
                  ),
                  Expanded(
                    child: KeyboardSafePanel(
                      minHeight: _keyboardMinPanelHeight,
                      onlyWithKeyboard: true,
                      child: desc.builder(context),
                    ),
                  ),
                ],
              ),
            );
          }
          return _buildNode(context, layoutSignal.value);
        },
      ),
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
            return DockPanelSurface(
              highlighted: isDropTarget,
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
                    onMerge: canMergeDock(layoutSignal.value, node)
                        ? () => _updateLayout(
                            mergeDockIntoNeighbor(layoutSignal.value, node),
                          )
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
                  Expanded(
                    child: KeyedSubtree(
                      key: ValueKey('dock-panel-${activeDesc.id}'),
                      // Unfolded tablets dock panels too; keep them usable
                      // when the on-screen keyboard shrinks the splits.
                      child: KeyboardSafePanel(
                        minHeight: _keyboardMinPanelHeight,
                        onlyWithKeyboard: true,
                        child: activeDesc.builder(context),
                      ),
                    ),
                  ),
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
        return MultiSplitViewTheme(
          data: MultiSplitViewThemeData(dividerThickness: AppTheme.panelGap),
          child: MultiSplitView(
            axis: axis,
            controller: controller,
            // The divider is the gap between floating panels: canvas shows
            // through, and a thin accent line appears only while resizing.
            dividerBuilder:
                (axis, index, resizable, dragging, highlighted, themeData) {
                  final active = dragging || highlighted;
                  return Center(
                    child: Container(
                      width: axis == Axis.horizontal ? 2 : double.infinity,
                      height: axis == Axis.vertical ? 2 : double.infinity,
                      decoration: BoxDecoration(
                        color: active
                            ? Theme.of(context).colorScheme.primary
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  );
                },
            builder: (context, area) {
              final i = controller.areas.indexOf(area);
              if (i < 0 || i >= children.length) {
                return const SizedBox.shrink();
              }
              return _buildNode(context, children[i]);
            },
          ),
        );
    }
  }

  void _updateLayout(DockNode next) {
    layoutSignal.value = next;
    onLayoutChanged?.call(next);
  }

  void _movePanelToDock(String panelId, DockTabs targetDock) {
    final updated = movePanelToDock(layoutSignal.value, panelId, targetDock);
    if (updated != null) _updateLayout(updated);
  }

  DockNode _replaceNode(
    DockNode current,
    DockNode target,
    DockNode replacement,
  ) => replaceDockNode(current, target, replacement);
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
    this.onMerge,
  });

  final List<WorkspacePanelDescriptor> descriptors;
  final int activeIndex;
  final bool isMaximized;
  final ValueChanged<int> onSelect;
  final VoidCallback onToggleMaximize;
  final VoidCallback? onClosePanel;
  final ValueChanged<Axis>? onSplit;

  /// Undoes a split: merges this dock's tabs back into its neighbor.
  final VoidCallback? onMerge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: IconTheme.merge(
        data: IconThemeData(color: scheme.onSurfaceVariant),
        child: Row(
          children: [
            Expanded(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: descriptors.length,
                separatorBuilder: (_, _) => const SizedBox(width: 2),
                itemBuilder: (context, i) {
                  final d = descriptors[i];
                  final active = i == activeIndex;
                  final fg = active
                      ? scheme.onSurface
                      : scheme.onSurfaceVariant;
                  final tabContent = InkWell(
                    onTap: () => onSelect(i),
                    borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Icon(d.icon, size: 14, color: fg),
                                const SizedBox(width: 6),
                                Text(
                                  d.title,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: fg,
                                    fontWeight: active
                                        ? FontWeight.w500
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            height: 2,
                            width: active ? 24 : 0,
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(1),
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
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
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
              _HeaderAction(
                icon: Icons.vertical_split,
                tooltip: 'Split Right',
                onPressed: () => onSplit!(Axis.horizontal),
              ),
              _HeaderAction(
                icon: Icons.horizontal_split,
                tooltip: 'Split Down',
                onPressed: () => onSplit!(Axis.vertical),
              ),
            ],
            if (onMerge != null)
              _HeaderAction(
                icon: Icons.call_merge,
                tooltip: 'Unsplit (Merge Back)',
                onPressed: onMerge!,
              ),
            if (onClosePanel != null)
              _HeaderAction(
                icon: Icons.close,
                tooltip: 'Hide Tab',
                onPressed: onClosePanel!,
              ),
            _HeaderAction(
              icon: isMaximized ? Icons.close_fullscreen : Icons.open_in_full,
              tooltip: isMaximized ? 'Restore Panel' : 'Maximize Panel',
              onPressed: onToggleMaximize,
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 14),
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
      style: IconButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        ),
      ),
      onPressed: onPressed,
    );
  }
}
