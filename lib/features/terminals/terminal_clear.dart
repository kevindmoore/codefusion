import 'dart:math';

import 'package:xterm/xterm.dart';

/// Removes everything above the line the cursor is on, scrolled-off output
/// included, so that line becomes the first. Returns output that draws the
/// kept line again (without its colours).
String clearAboveCursor(Terminal screen) {
  final buffer = screen.buffer;
  final lines = buffer.lines;
  final cursor = buffer.absoluteCursorY;
  // A long line wraps over several rows; keep all of it that is in view.
  var first = cursor;
  while (first > buffer.scrollBack && lines[first].isWrapped) {
    first--;
  }
  final text = [for (var i = first; i <= cursor; i++) lines[i].getText()]
      .join()
      .trimRight();
  final column = buffer.cursorX;

  lines.trimStart(first);
  while (lines.length < buffer.viewHeight) {
    lines.push(BufferLine(buffer.viewWidth));
  }
  buffer.setCursorY(max(0, cursor - first));
  screen.notifyListeners();
  return '$text\x1b[${column + 1}G';
}
