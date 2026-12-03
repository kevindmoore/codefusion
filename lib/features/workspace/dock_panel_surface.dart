import 'package:codefusion/app/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// A docked panel floating on the canvas: rounded panel shade, with an
/// accent outline while a dragged tab hovers over it.
class DockPanelSurface extends StatelessWidget {
  const DockPanelSurface({
    required this.child,
    this.highlighted = false,
    super.key,
  });

  final Widget child;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppTheme.radiusMedium);
    return Container(
      foregroundDecoration: highlighted
          ? BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: scheme.primary, width: 2),
            )
          : null,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: radius,
      ),
      clipBehavior: Clip.antiAlias,
      // Ink (list selection, splashes) must paint above the panel shade,
      // not on the Scaffold's Material underneath it.
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}
