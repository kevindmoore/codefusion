import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:xterm/xterm.dart';

/// Copy and paste for a terminal view, the way each platform's own
/// terminal does it. On Windows and Linux (Windows Terminal's rules):
/// Ctrl+C copies when text is selected and otherwise interrupts, Ctrl+V and
/// Ctrl+Shift+V paste, Ctrl+Shift+C copies, and a right-click copies the
/// selection or, with none, pastes. On a Mac, xterm's own ⌘C / ⌘V apply and
/// a right-click only copies.
class TerminalClipboard {
  TerminalClipboard(this.terminal, this.controller);

  final Terminal terminal;
  final TerminalController controller;

  static bool get _isApple =>
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.iOS;

  /// Copies the selected text and clears the selection; false with none.
  Future<bool> copy() async {
    final selection = controller.selection;
    if (selection == null) return false;
    final text = terminal.buffer.getText(selection);
    controller.clearSelection();
    if (text.isEmpty) return false;
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  }

  Future<void> paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (text == null || text.isEmpty) return;
    controller.clearSelection();
    terminal.paste(text);
  }

  /// For [TerminalView.onKeyEvent]: handles the copy and paste keys before
  /// the terminal sees them.
  KeyEventResult onKey(FocusNode node, KeyEvent event) {
    if (_isApple || event is KeyUpEvent) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    if (!keys.isControlPressed || keys.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.keyC &&
        (keys.isShiftPressed || controller.selection != null)) {
      unawaited(copy());
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyV) {
      unawaited(paste());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// For [TerminalView.onSecondaryTapUp].
  void onRightClick(TapUpDetails details, CellOffset offset) {
    if (controller.selection != null) {
      unawaited(copy());
    } else if (!_isApple) {
      unawaited(paste());
    }
  }
}
