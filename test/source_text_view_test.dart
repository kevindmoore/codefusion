import 'package:codefusion/features/files/source_text_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Select All then copy gives the file with its line breaks', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    const lines = [
      'void main() {',
      '  /* a comment',
      '     over two lines */',
      '',
      "  print('hi');",
      '}',
    ];
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SourceTextView(filePath: '/p/main.dart', lines: lines),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Focus the selection area, then ⌘A, ⌘C.
    await tester.tap(find.textContaining('print', findRichText: true));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();

    // Exactly the file: line breaks kept, no line numbers.
    expect(copied, lines.join('\n'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
