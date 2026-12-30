import 'dart:math' as math;

import 'package:codefusion/app/keyboard_height.dart';
import 'package:flutter/scheduler.dart';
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
class KeyboardSafePanel extends StatefulWidget {
  const KeyboardSafePanel({
    required this.child,
    this.minHeight = 480,
    this.onlyWithKeyboard = false,
    this.minHeightWithoutKeyboard = 0,
    this.pinBottom = false,
    super.key,
  });

  /// With [onlyWithKeyboard], the smallest height the panel is laid out at
  /// while the keyboard is closed: a short desktop split scrolls below it.
  final double minHeightWithoutKeyboard;

  final Widget child;

  /// The smallest height the panel is laid out at.
  final double minHeight;

  /// Applies [minHeight] only while the on-screen keyboard is open; other
  /// times [minHeightWithoutKeyboard] applies.
  final bool onlyWithKeyboard;

  /// Keeps the panel's bottom edge in view while the keyboard is open. For
  /// panels that end in an input bar (the chat): only the text field scrolls
  /// itself into view, which would leave the buttons under it cut off.
  final bool pinBottom;

  @override
  State<KeyboardSafePanel> createState() => _KeyboardSafePanelState();
}

class _KeyboardSafePanelState extends State<KeyboardSafePanel> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Runs after layout so the new keyboard height is in the scroll extent.
  void _scrollToBottom() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final max = _controller.position.maxScrollExtent;
      if (_controller.offset != max) _controller.jumpTo(max);
    });
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardHeight(
      builder: (context, keyboard) {
        final keyboardOpen = keyboard > 0;
        if (widget.pinBottom && keyboardOpen) _scrollToBottom();
        return LayoutBuilder(
          builder: (context, box) {
            final available = box.maxHeight;
            final enforce = !widget.onlyWithKeyboard || keyboardOpen;
            final minHeight = enforce
                ? widget.minHeight
                : widget.minHeightWithoutKeyboard;
            final height = available.isFinite
                ? math.max(available, minHeight)
                : widget.minHeight;
            final scrolls = height > available;
            return SingleChildScrollView(
              controller: _controller,
              primary: false,
              physics: scrolls
                  ? const ClampingScrollPhysics()
                  : const NeverScrollableScrollPhysics(),
              child: SizedBox(height: height, child: widget.child),
            );
          },
        );
      },
    );
  }
}
