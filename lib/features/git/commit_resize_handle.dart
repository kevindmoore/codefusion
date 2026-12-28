import 'package:material_ui/material_ui.dart';

/// The bar above the commit message box: drag it up for a bigger box, down
/// for a smaller one, or double-click it to go back to the automatic size.
class CommitResizeHandle extends StatelessWidget {
  const CommitResizeHandle({
    super.key,
    required this.onStart,
    required this.onDrag,
    required this.onEnd,
    required this.onReset,
  });

  final VoidCallback onStart;

  /// How far the pointer moved down since the last call.
  final ValueChanged<double> onDrag;
  final VoidCallback onEnd;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Drag to resize the commit message. Double-click to reset.',
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeRow,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (_) => onStart(),
          onVerticalDragUpdate: (d) => onDrag(d.delta.dy),
          onVerticalDragEnd: (_) => onEnd(),
          onVerticalDragCancel: onEnd,
          onDoubleTap: onReset,
          child: SizedBox(
            height: 14,
            child: Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
