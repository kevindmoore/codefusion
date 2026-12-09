import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/workspace/workspace_panel_descriptor.dart';
import 'package:material_ui/material_ui.dart';

/// Tab strip and window-action buttons (split, merge, close, minimize,
/// maximize) at the top of a docked panel.
class DockHeaderBar extends StatelessWidget {
  const DockHeaderBar({
    super.key,
    required this.descriptors,
    required this.activeIndex,
    required this.isMaximized,
    required this.onSelect,
    required this.onToggleMaximize,
    this.onMinimize,
    this.onClosePanel,
    this.onSplit,
    this.onMerge,
  });

  final List<WorkspacePanelDescriptor> descriptors;
  final int activeIndex;
  final bool isMaximized;
  final ValueChanged<int> onSelect;
  final VoidCallback onToggleMaximize;
  final VoidCallback? onMinimize;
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
            if (onMinimize != null)
              _HeaderAction(
                icon: Icons.minimize,
                tooltip: 'Minimize Panel',
                onPressed: onMinimize!,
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
