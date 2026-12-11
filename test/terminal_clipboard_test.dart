import 'package:codefusion/features/terminals/terminal_clipboard.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

void main() {
  late String? clipboard;
  late StringBuffer sent;
  late Terminal terminal;
  late TerminalController controller;

  setUp(() {
    clipboard = null;
    sent = StringBuffer();
    terminal = Terminal()..onOutput = sent.write;
    controller = TerminalController();
  });

  Future<void> pump(WidgetTester tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String?;
        } else if (call.method == 'Clipboard.getData') {
          return {'text': clipboard};
        }
        return null;
      },
    );
    final keys = TerminalClipboard(terminal, controller);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TerminalView(
            terminal,
            controller: controller,
            autofocus: true,
            hardwareKeyboardOnly: true,
            onKeyEvent: keys.onKey,
            onSecondaryTapUp: keys.onRightClick,
          ),
        ),
      ),
    );
    await tester.pump();
    terminal.write('hello world\r\n');
    await tester.pump();
  }

  void selectHello() => controller.setSelection(
    terminal.buffer.createAnchor(0, 0),
    terminal.buffer.createAnchor(5, 0),
  );

  Future<void> ctrl(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool shift = false,
  }) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
  }

  final windows = TargetPlatformVariant.only(TargetPlatform.windows);

  group('on Windows', () {
    testWidgets('Ctrl+C copies a selection instead of interrupting', (
      tester,
    ) async {
      await pump(tester);
      selectHello();
      await ctrl(tester, LogicalKeyboardKey.keyC);
      expect(clipboard, 'hello');
      expect(sent.toString(), isEmpty);
      expect(controller.selection, isNull);

      // No selection: Ctrl+C is the interrupt again.
      await ctrl(tester, LogicalKeyboardKey.keyC);
      expect(sent.toString(), '\x03');
    }, variant: windows);

    testWidgets('Ctrl+Shift+C copies; Ctrl+V pastes', (tester) async {
      await pump(tester);
      selectHello();
      await ctrl(tester, LogicalKeyboardKey.keyC, shift: true);
      expect(clipboard, 'hello');

      clipboard = 'echo pasted';
      await ctrl(tester, LogicalKeyboardKey.keyV);
      expect(sent.toString(), contains('echo pasted'));
    }, variant: windows);

    testWidgets('right-click copies a selection, or pastes', (tester) async {
      await pump(tester);
      final keys = TerminalClipboard(terminal, controller);
      selectHello();
      keys.onRightClick(
        TapUpDetails(kind: PointerDeviceKind.mouse),
        const CellOffset(0, 0),
      );
      await tester.pump();
      expect(clipboard, 'hello');
      expect(sent.toString(), isEmpty);

      keys.onRightClick(
        TapUpDetails(kind: PointerDeviceKind.mouse),
        const CellOffset(0, 0),
      );
      await tester.pump();
      expect(sent.toString(), contains('hello'));
    }, variant: windows);
  });
}
