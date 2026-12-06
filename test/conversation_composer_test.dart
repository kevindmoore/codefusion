import 'package:codefusion/features/conversation/conversation_composer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late TextEditingController controller;
  var sent = 0;
  var queued = 0;
  final removed = <int>[];

  Future<void> pump(
    WidgetTester tester, {
    bool working = false,
    List<String> waiting = const [],
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationComposer(
            controller: controller,
            attachedPaths: const [],
            pickers: const SizedBox.shrink(),
            onAttach: () {},
            onRemoveAttachment: (_) {},
            onSubmit: () => sent++,
            onQueue: working ? () => queued++ : null,
            queued: waiting,
            onRemoveQueued: removed.add,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump();
  }

  Future<void> chord(
    WidgetTester tester,
    List<LogicalKeyboardKey> modifiers,
    LogicalKeyboardKey key,
  ) async {
    for (final m in modifiers) {
      await tester.sendKeyDownEvent(m);
    }
    await tester.sendKeyEvent(key);
    for (final m in modifiers.reversed) {
      await tester.sendKeyUpEvent(m);
    }
    await tester.pump();
  }

  setUp(() {
    controller = TextEditingController();
    sent = 0;
    queued = 0;
    removed.clear();
  });

  final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

  testWidgets('Command-Enter and Control-Enter send; Enter does not', (
    tester,
  ) async {
    await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(sent, 0);

    await chord(tester, [
      LogicalKeyboardKey.metaLeft,
    ], LogicalKeyboardKey.enter);
    expect(sent, 1);
    await chord(tester, [
      LogicalKeyboardKey.controlLeft,
    ], LogicalKeyboardKey.enter);
    expect(sent, 2);
    await chord(tester, [
      LogicalKeyboardKey.metaLeft,
    ], LogicalKeyboardKey.numpadEnter);
    expect(sent, 3);
  }, variant: mac);

  testWidgets(
    'Queue only shows while a task runs, Shift-Command-Enter queues',
    (tester) async {
      await pump(tester);
      expect(find.text('Queue'), findsNothing);
      expect(find.text('Send'), findsOneWidget);

      await pump(tester, working: true);
      expect(find.text('Queue'), findsOneWidget);
      expect(find.text('Send now'), findsOneWidget);

      await chord(tester, [
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.shiftLeft,
      ], LogicalKeyboardKey.enter);
      expect(queued, 1);
      expect(sent, 0);

      await tester.tap(find.text('Queue'));
      expect(queued, 2);
      await tester.tap(find.text('Send now'));
      expect(sent, 1);
    },
    variant: mac,
  );

  testWidgets('queued messages are listed and can be removed', (tester) async {
    await pump(tester, working: true, waiting: ['first', 'second']);
    expect(find.text('Queued: first'), findsOneWidget);
    expect(find.text('Queued: second'), findsOneWidget);

    // The chip's delete icon is the last icon inside it.
    final second = find.widgetWithText(InputChip, 'Queued: second');
    await tester.tap(
      find.descendant(of: second, matching: find.byType(Icon)).last,
    );
    expect(removed, [1]);
  }, variant: mac);
}
