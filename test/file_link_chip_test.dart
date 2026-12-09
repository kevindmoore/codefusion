import 'package:codefusion/features/conversation/file_link_chip.dart';
import 'package:codefusion/features/conversation/formatted_message_text.dart';
import 'package:codefusion/features/conversation/message_bubble.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _longPath =
    'packages/host_client/lib/src/really/deeply/nested/directory/'
    'structure/for/testing/long_file_name_that_keeps_going.dart';

ChatEntry _reply(String text) =>
    ChatEntry(id: 'a1', role: 'assistant', text: text);

/// Pumps [entry] in a [MessageBubble] of the given width and records every
/// opened link and every clipboard write.
Future<({List<(String, int?)> opened, List<String> clipboard})> _pump(
  WidgetTester tester,
  ChatEntry entry, {
  double width = 800,
}) async {
  final opened = <(String, int?)>[];
  final clipboard = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: SingleChildScrollView(
              child: MessageBubble(
                entry: entry,
                onOpenFileLink: (path, line) => opened.add((path, line)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return (opened: opened, clipboard: clipboard);
}

void main() {
  testWidgets('copy beside a file link copies the full path without line', (
    tester,
  ) async {
    final rec = await _pump(
      tester,
      _reply('Fixed lib/features/home/home_page.dart:42 and $_longPath:7.'),
    );

    expect(find.byType(FileLinkChip), findsNWidgets(2));
    expect(find.byTooltip(FileLinkChip.copyTooltip), findsNWidgets(2));

    await tester.tap(find.byTooltip(FileLinkChip.copyTooltip).first);
    await tester.pump();
    expect(rec.clipboard, ['lib/features/home/home_page.dart']);
    // Brief confirmation: check mark and "Copied" tooltip, then back.
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.byTooltip('Copied'), findsOneWidget);
    expect(rec.opened, isEmpty, reason: 'copying must not open the file');

    await tester.tap(find.byTooltip(FileLinkChip.copyTooltip).last);
    await tester.pump();
    expect(rec.clipboard.last, _longPath);

    await tester.pump(const Duration(seconds: 2));
    expect(find.byIcon(Icons.check), findsNothing);
    expect(find.byTooltip(FileLinkChip.copyTooltip), findsNWidgets(2));
  });

  testWidgets('tapping the file link still opens the file at its line', (
    tester,
  ) async {
    final rec = await _pump(
      tester,
      _reply('See lib/features/home/home_page.dart:42 for details.'),
    );

    await tester.tap(find.byType(ActionChip));
    await tester.pump();
    expect(rec.opened, [('lib/features/home/home_page.dart', 42)]);
    expect(rec.clipboard, isEmpty, reason: 'opening must not copy');
  });

  testWidgets('narrow screens keep the copy button visible without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final rec = await _pump(
      tester,
      _reply('Changed $_longPath:12 and lib/a.dart:3.'),
      width: 320,
    );

    expect(tester.takeException(), isNull);
    final bubble = tester.getRect(find.byType(MessageBubble));
    final copies = find.byTooltip(FileLinkChip.copyTooltip);
    expect(copies, findsNWidgets(2));
    for (var i = 0; i < 2; i++) {
      final rect = tester.getRect(copies.at(i));
      expect(rect.right, lessThanOrEqualTo(bubble.right));
      expect(rect.width, greaterThan(0));
    }
    // The long label ellipsizes instead of pushing the button off screen.
    final chip = tester.getRect(find.byType(ActionChip).first);
    final copy = tester.getRect(copies.first);
    expect(copy.left, greaterThanOrEqualTo(chip.right - 0.5));

    await tester.tap(copies.first);
    await tester.pump();
    expect(rec.clipboard, [_longPath]);
    await tester.pump(const Duration(seconds: 2));
  });

  // The blue file names users see are inline `code` spans in the reply text.
  Finder inlineCopies() => find.descendant(
    of: find.byType(FormattedMessageText),
    matching: find.byTooltip(FileLinkChip.copyTooltip),
  );

  testWidgets('blue inline file names get a copy button with the full path', (
    tester,
  ) async {
    final rec = await _pump(
      tester,
      _reply(
        'Edited `$_longPath:120` and `pubspec.yaml`, then ran '
        '`flutter test` and read `widget.text`.',
      ),
    );

    // Two file names, so two inline buttons; the command and the member
    // access get none.
    expect(inlineCopies(), findsNWidgets(2));

    await tester.tap(inlineCopies().first);
    await tester.pump();
    expect(rec.clipboard, [_longPath], reason: 'no :120 suffix, no cut');
    expect(find.byTooltip('Copied'), findsOneWidget);

    await tester.tap(inlineCopies().last);
    await tester.pump();
    expect(rec.clipboard.last, 'pubspec.yaml');
    expect(rec.opened, isEmpty);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('inline file copy buttons fit a 320 px phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final rec = await _pump(
      tester,
      _reply('- Updated `$_longPath`\n- Also `lib/main.dart`'),
      width: 320,
    );

    expect(tester.takeException(), isNull);
    expect(inlineCopies(), findsNWidgets(2));
    final bubble = tester.getRect(find.byType(MessageBubble));
    for (var i = 0; i < 2; i++) {
      final rect = tester.getRect(inlineCopies().at(i));
      expect(rect.right, lessThanOrEqualTo(bubble.right));
      expect(rect.height, lessThanOrEqualTo(24));
    }
    await tester.tap(inlineCopies().first);
    await tester.pump();
    expect(rec.clipboard, [_longPath]);
    await tester.pump(const Duration(seconds: 2));
  });
}
