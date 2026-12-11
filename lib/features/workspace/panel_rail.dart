import 'package:codefusion/app/app_shortcuts.dart';
import 'package:codefusion/features/workspace/dock_layout_ops.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// The side bar down the left edge: every view by icon and name, so each can
/// be found and opened with one click, even when its tab is scrolled out of
/// a dock or was never in the saved layout. Views on screen now are
/// highlighted. Settings sits apart at the bottom and opens its own window.
class PanelRail extends StatelessWidget {
  const PanelRail({
    super.key,
    required this.registry,
    required this.layoutSignal,
    required this.maximizedPanelId,
    required this.onOpen,
    this.minimizedPanelIds,
    this.onOpenSettings,
  });

  final Map<String, WorkspacePanelDescriptor> registry;
  final ReadonlySignal<DockNode> layoutSignal;
  final ReadonlySignal<String?> maximizedPanelId;
  final ReadonlySignal<List<String>>? minimizedPanelIds;
  final ValueChanged<String> onOpen;

  /// Opens the Settings window. Without it, Settings opens as a panel.
  final VoidCallback? onOpenSettings;

  static const width = 68.0;

  static const _pinnedBottom = 'settings';

  /// The panel each dock shows now (its active tab), or only the maximized
  /// one. Minimized panels are excluded.
  static Set<String> visiblePanels(
    DockNode root,
    String? maximized, {
    Set<String> minimized = const {},
  }) {
    if (maximized != null && !minimized.contains(maximized)) return {maximized};
    final visibleRoot = visibleDockLayout(root, minimized);
    if (visibleRoot == null) return const {};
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

    walk(visibleRoot);
    return shown;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(right: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SignalBuilder(
        builder: (context) {
          final shown = visiblePanels(
            layoutSignal.value,
            maximizedPanelId.value,
            minimized: (minimizedPanelIds?.value ?? const <String>[]).toSet(),
          );
          Widget button(WorkspacePanelDescriptor d) => _RailButton(
            descriptor: d,
            selected: shown.contains(d.id),
            onPressed: () => onOpen(d.id),
          );
          final settings = registry[_pinnedBottom];
          final openSettings = onOpenSettings;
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
              if (settings != null) ...[
                Divider(height: 1, color: scheme.outlineVariant),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: openSettings == null
                      ? button(settings)
                      : _RailButton(
                          descriptor: settings,
                          selected: false,
                          tooltip: 'Settings (${AppShortcuts.hint(',')})',
                          onPressed: openSettings,
                        ),
                ),
              ],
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
    this.tooltip,
  });

  final WorkspacePanelDescriptor descriptor;
  final bool selected;
  final VoidCallback onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Tooltip(
      message: tooltip ?? descriptor.title,
      waitDuration: const Duration(milliseconds: 500),
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onPressed,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(descriptor.icon, size: 20, color: color),
                      const SizedBox(height: 3),
                      Text(
                        descriptor.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: color,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // A bar on the edge marks a view that is on screen.
              if (selected)
                Container(
                  width: 3,
                  height: 28,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
