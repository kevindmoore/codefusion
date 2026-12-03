import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Keeps a panel usable when the on-screen keyboard takes most of the
/// screen height.
///
/// The panel is laid out at least [minHeight] tall. When less space is
/// available, the panel scrolls as a page instead of overflowing, and the
/// focused text field brings itself into view (EditableText calls
/// `showOnScreen` when the keyboard changes the window metrics).
///
/// The widget tree is the same whether or not it scrolls, so opening the
/// keyboard never rebuilds the panel from scratch. Rebuilding it would drop
/// the focused field's focus and close the keyboard again.
class KeyboardSafePanel extends StatelessWidget {
  const KeyboardSafePanel({
    required this.child,
    this.minHeight = 480,
    this.onlyWithKeyboard = false,
    super.key,
  });

  final Widget child;

  /// The smallest height the panel is laid out at.
  final double minHeight;

  /// Applies [minHeight] only while the on-screen keyboard is open, so
  /// desktop panels in short splits keep shrinking as before.
  final bool onlyWithKeyboard;

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return LayoutBuilder(
      builder: (context, box) {
        final available = box.maxHeight;
        final enforce = !onlyWithKeyboard || keyboardOpen;
        final height = available.isFinite
            ? (enforce ? math.max(available, minHeight) : available)
            : minHeight;
        final scrolls = height > available;
        return SingleChildScrollView(
          primary: false,
          physics: scrolls
              ? const ClampingScrollPhysics()
              : const NeverScrollableScrollPhysics(),
          child: SizedBox(height: height, child: child),
        );
      },
    );
  }
}
