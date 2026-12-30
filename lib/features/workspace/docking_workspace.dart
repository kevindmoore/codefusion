import 'dart:math' as math;

import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/keyboard_safe_panel.dart';
import 'package:codefusion/features/workspace/dock_header_bar.dart';
import 'package:codefusion/features/workspace/dock_layout_ops.dart';
import 'package:codefusion/features/workspace/dock_node.dart';
import 'package:codefusion/features/workspace/dock_panel_surface.dart';
import 'package:codefusion/features/workspace/workspace_panel_descriptor.dart';
import 'package:material_ui/material_ui.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:signals/signals_flutter.dart';

export 'dock_node.dart';
export 'workspace_panel_descriptor.dart';

/// Smallest docked panel body while the on-screen keyboard is open.
const _keyboardMinPanelHeight = 320.0;

/// Smallest docked panel body otherwise. A shorter split (a small or
/// half-screen window) scrolls the panel instead of overflowing it. A
/// panel can ask for more ([WorkspacePanelDescriptor.minHeight]).
const dockPanelMinHeight = 240.0;

class DockingWorkspace extends StatelessWidget {
  const DockingWorkspace({
    super.key,
    required this.layoutSignal,
    required this.maximizedPanelId,
    required this.registry,
    this.minimizedPanelIds,
    this.onMinimizePanel,
    this.onRestoreAllMinimized,
    this.onLayoutChanged,
  });

  final Signal<DockNode> layoutSignal;
  final Signal<String?> maximizedPanelId;
  final Map<String, WorkspacePanelDescriptor> registry;
  final ReadonlySignal<List<String>>? minimizedPanelIds;
  final ValueChanged<String>? onMinimizePanel;
  final VoidCallback? onRestoreAllMinimized;
  final ValueChanged<DockNode>? onLayoutChanged;

  /// A docked panel's body: at least [desc]'s minimum height (by default
  /// [dockPanelMinHeight]) tall, and taller while the on-screen keyboard is
  /// open (unfolded tablets dock panels too), scrolling when the split is
  /// shorter.
  static Widget panelBody(BuildContext context, WorkspacePanelDescriptor desc) {
    final min = desc.minHeight ?? dockPanelMinHeight;
    return KeyboardSafePanel(
      minHeight: math.max(min, _keyboardMinPanelHeight),
      onlyWithKeyboard: true,
      minHeightWithoutKeyboard: min,
      child: desc.builder(context),
    );
  }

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
          final minimized = (minimizedPanelIds?.value ?? const <String>[])
              .toSet();
          final maxId = maximizedPanelId.value;
          if (maxId != null &&
              registry.containsKey(maxId) &&
              !minimized.contains(maxId)) {
            final desc = registry[maxId]!;
            return DockPanelSurface(
              child: Column(
                children: [
                  DockHeaderBar(
                    descriptors: [desc],
                    activeIndex: 0,
                    isMaximized: true,
                    onSelect: (_) {},
                    onMinimize: onMinimizePanel == null
                        ? null
                        : () => onMinimizePanel!(desc.id),
                    onToggleMaximize: () => maximizedPanelId.value = null,
                  ),
                  Expanded(child: panelBody(context, desc)),
                ],
              ),
            );
          }
          final root = layoutSignal.value;
          if (!_hasVisiblePanel(root, minimized)) {
            return _EmptyMinimizedWorkspace(
              onRestoreAll: onRestoreAllMinimized,
            );
          }
          return _buildNode(context, root, minimized);
        },
      ),
    );
  }

  bool _hasVisiblePanel(DockNode node, Set<String> minimized) {
    switch (node) {
      case DockTabs(:final panelIds):
        return panelIds.any(
          (id) => registry.containsKey(id) && !minimized.contains(id),
        );
      case DockSplit(:final children):
        return children.any((c) => _hasVisiblePanel(c, minimized));
    }
  }

  Widget _buildNode(
    BuildContext context,
    DockNode node,
    Set<String> minimized,
  ) {
    switch (node) {
      case DockTabs(:final panelIds, :final activeIndex):
        final safeIds = panelIds
            .where((id) => registry.containsKey(id) && !minimized.contains(id))
            .toList();
        if (safeIds.isEmpty) {
          return const Center(child: Text('Empty dock'));
        }
        final activeId = panelIds.isEmpty
            ? null
            : panelIds[activeIndex.clamp(0, panelIds.length - 1)];
        final resolvedIdx = activeId == null ? -1 : safeIds.indexOf(activeId);
        final idx = resolvedIdx >= 0
            ? resolvedIdx
            : activeIndex.clamp(0, safeIds.length - 1);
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
                  DockHeaderBar(
                    descriptors: safeIds.map((id) => registry[id]!).toList(),
                    activeIndex: idx,
                    isMaximized: false,
                    onSelect: (newIdx) {
                      final pickedId = safeIds[newIdx];
                      final origIdx = panelIds.indexOf(pickedId);
                      _updateLayout(
                        _replaceNode(
                          layoutSignal.value,
                          node,
                          DockTabs(
                            panelIds: panelIds,
                            activeIndex: origIdx >= 0 ? origIdx : 0,
                          ),
                        ),
                      );
                    },
                    onMinimize: onMinimizePanel == null
                        ? null
                        : () => onMinimizePanel!(activeDesc.id),
                    onToggleMaximize: () =>
                        maximizedPanelId.value = activeDesc.id,
                    onClosePanel: safeIds.length > 1
                        ? () {
                            final updated = [...panelIds]
                              ..remove(activeDesc.id);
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
                      final remaining = [...panelIds]..remove(activeDesc.id);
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
                      child: panelBody(context, activeDesc),
                    ),
                  ),
                ],
              ),
            );
          },
        );

      case DockSplit(:final axis, :final weights, :final children):
        final visibleChildren = <DockNode>[];
        final visibleWeights = <double>[];
        for (var i = 0; i < children.length; i++) {
          if (!_hasVisiblePanel(children[i], minimized)) continue;
          visibleChildren.add(children[i]);
          visibleWeights.add(i < weights.length ? weights[i] : 1.0);
        }
        if (visibleChildren.isEmpty) {
          return const SizedBox.shrink();
        }
        if (visibleChildren.length == 1) {
          return _buildNode(context, visibleChildren.first, minimized);
        }
        final controller = MultiSplitViewController(
          areas: List.generate(visibleChildren.length, (i) {
            return Area(flex: visibleWeights[i], min: 0.12);
          }),
        );
        return MultiSplitViewTheme(
          data: MultiSplitViewThemeData(dividerThickness: AppTheme.panelGap),
          child: MultiSplitView(
            axis: axis,
            controller: controller,
            // Kept in the layout, or the next rebuild would undo it.
            onDividerDragEnd: (_) => _updateLayout(
              _replaceNode(
                layoutSignal.value,
                node,
                DockSplit(
                  axis: axis,
                  weights: [
                    for (var i = 0; i < children.length; i++)
                      switch (visibleChildren.indexOf(children[i])) {
                        final v when v >= 0 =>
                          controller.areas[v].flex ?? visibleWeights[v],
                        _ => i < weights.length ? weights[i] : 1.0,
                      },
                  ],
                  children: children,
                ),
              ),
            ),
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
              if (i < 0 || i >= visibleChildren.length) {
                return const SizedBox.shrink();
              }
              return _buildNode(context, visibleChildren[i], minimized);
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

class _EmptyMinimizedWorkspace extends StatelessWidget {
  const _EmptyMinimizedWorkspace({this.onRestoreAll});

  final VoidCallback? onRestoreAll;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DockPanelSurface(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.web_asset_off_outlined,
              size: 28,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              'All panels are minimized',
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
            if (onRestoreAll != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onRestoreAll,
                icon: const Icon(Icons.unfold_more, size: 16),
                label: const Text('Restore All'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
