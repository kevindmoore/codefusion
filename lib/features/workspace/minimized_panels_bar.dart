import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/workspace/workspace_panel_descriptor.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// Bottom bar for the desktop workspace showing minimized panels as compact
/// chips that restore their panel on click. Collapses completely when nothing
/// is minimized.
class MinimizedPanelsBar extends StatelessWidget {
  const MinimizedPanelsBar({
    super.key,
    required this.minimizedPanelIds,
    required this.registry,
    required this.onRestore,
    required this.onRestoreAll,
  });

  final ReadonlySignal<List<String>> minimizedPanelIds;
  final Map<String, WorkspacePanelDescriptor> registry;
  final ValueChanged<String> onRestore;
  final VoidCallback onRestoreAll;

  static const height = 34.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SignalBuilder(
      builder: (context) {
        final descriptors = [
          for (final id in minimizedPanelIds.value) ?registry[id],
        ];
        if (descriptors.isEmpty) return const SizedBox.shrink();

        return Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: [
              Text(
                'Minimized',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: descriptors.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, index) {
                    final d = descriptors[index];
                    return Center(
                      child: _MinimizedChip(
                        descriptor: d,
                        onTap: () => onRestore(d.id),
                      ),
                    );
                  },
                ),
              ),
              if (descriptors.length > 1) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: onRestoreAll,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 24),
                    textStyle: const TextStyle(fontSize: 11),
                  ),
                  child: const Text('Restore all'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _MinimizedChip extends StatelessWidget {
  const _MinimizedChip({required this.descriptor, required this.onTap});

  final WorkspacePanelDescriptor descriptor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'Restore ${descriptor.title}',
      child: Material(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          child: Container(
            height: 24,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              border: Border.all(color: scheme.outlineVariant),
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(descriptor.icon, size: 13, color: scheme.onSurfaceVariant),
                const SizedBox(width: 5),
                Text(
                  descriptor.title,
                  style: TextStyle(fontSize: 11, color: scheme.onSurface),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
