import 'package:codefusion/features/conversation/formatted_message_text.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  String? clipboard;

  Future<void> pump(WidgetTester tester, String text) async {
    clipboard = null;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SelectionArea(child: FormattedMessageText(text: text)),
        ),
      ),
    );
  }

  testWidgets('clicking inline code copies the whole span', (tester) async {
    const command = 'flutter run -d macos --dart-define=A=b';
    await pump(tester, 'Run `$command` from the project root.');

    await tester.tapOnText(find.textRange.ofSubstring('macos'));
    await tester.pump();

    expect(clipboard, command);
    expect(find.text('Copied: $command'), findsOneWidget);

    // The note goes away on its own.
    await tester.pumpAndSettle(); // Slides in; its timer starts.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.textContaining('Copied:'), findsNothing);
  });

  testWidgets('a path with dots and slashes copies in full', (tester) async {
    const path = 'lib/features/conversation/speech_input_button.dart:42';
    await pump(tester, '- See `$path` for details');
    await tester.tapOnText(find.textRange.ofSubstring('speech_input'));
    await tester.pump();
    expect(clipboard, path);
  });

  testWidgets(
    'a drag that starts on inline code selects it, and ⌘C copies it',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(
        tester,
        '1. Check that it took:\n'
        '   `docker compose exec auth env | grep URI_ALLOW_LIST`\n\n'
        'Then reply.',
      );
      await tester.pumpAndSettle();

      // Past the indent, on the word "docker" in the code span.
      final start = tester.getTopLeft(find.textContaining('docker compose'));
      final gesture = await tester.startGesture(
        start + const Offset(60, 8),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await gesture.moveTo(
        tester.getBottomRight(find.textContaining('Then reply')) -
            const Offset(1, 2),
      );
      await tester.pump();
      await gesture.up();
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();

      expect(
        clipboard,
        contains('compose exec auth env | grep URI_ALLOW_LIST'),
      );
      expect(clipboard, contains('Then reply'));
      await tester.pump(const Duration(seconds: 2));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets('inline code lets the selection highlight show through', (
    tester,
  ) async {
    await pump(tester, 'Run `flutter test` now.');
    final rich = tester.widget<RichText>(find.byType(RichText).first);
    TextSpan? code;
    rich.text.visitChildren((span) {
      if (span is TextSpan && span.text == 'flutter test') code = span;
      return code == null;
    });
    // An opaque span background hides the highlight painted beneath it.
    expect(code!.style!.backgroundColor!.a, lessThan(0.5));
  });

  testWidgets('clicking plain prose copies nothing', (tester) async {
    await pump(tester, 'Plain words and `code` here.');
    await tester.tapOnText(find.textRange.ofSubstring('Plain'));
    await tester.pump();
    expect(clipboard, isNull);
  });
}
