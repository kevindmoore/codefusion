import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// A strip of icons down the left edge, one per panel, so every view can be
/// found and opened with one click, even when its tab is scrolled out of a
/// dock or was never in the saved layout. Panels showing now are
/// highlighted. Settings sits apart at the bottom.
class PanelRail extends StatelessWidget {
  const PanelRail({
    super.key,
    required this.registry,
    required this.layoutSignal,
    required this.maximizedPanelId,
    required this.onOpen,
  });

  final Map<String, WorkspacePanelDescriptor> registry;
  final ReadonlySignal<DockNode> layoutSignal;
  final ReadonlySignal<String?> maximizedPanelId;
  final ValueChanged<String> onOpen;

  static const _pinnedBottom = 'settings';

  /// The panel each dock shows now (its active tab), or only the maximized
  /// one.
  static Set<String> visiblePanels(DockNode root, String? maximized) {
    if (maximized != null) return {maximized};
    final shown = <String>{};
    void walk(DockNode node) {
      switch (node) {
        case DockTabs(:final panelIds, :final activeIndex):
          if (panelIds.isNotEmpty) {
            shown.add(panelIds[activeIndex.clamp(0, panelIds.length - 1)]);
          }
        case DockSplit(:final children):
          children.forEach(walk);
      }
    }

    walk(root);
    return shown;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 44,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(right: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SignalBuilder(
        builder: (context) {
          final shown = visiblePanels(
            layoutSignal.value,
            maximizedPanelId.value,
          );
          Widget button(WorkspacePanelDescriptor d) => _RailButton(
            descriptor: d,
            selected: shown.contains(d.id),
            onPressed: () => onOpen(d.id),
          );
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  children: [
                    for (final d in registry.values)
                      if (d.id != _pinnedBottom) button(d),
                  ],
                ),
              ),
              if (registry[_pinnedBottom] case final settings?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: button(settings),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({
    required this.descriptor,
    required this.selected,
    required this.onPressed,
  });

  final WorkspacePanelDescriptor descriptor;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Center(
            child: IconButton(
              tooltip: descriptor.title,
              isSelected: selected,
              iconSize: 20,
              visualDensity: VisualDensity.compact,
              color: scheme.onSurfaceVariant,
              selectedIcon: Icon(descriptor.icon, color: scheme.primary),
              icon: Icon(descriptor.icon),
              onPressed: onPressed,
            ),
          ),
          // A bar on the edge marks a panel that is on screen.
          if (selected)
            Container(
              width: 3,
              height: 20,
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
