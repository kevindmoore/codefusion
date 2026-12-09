import 'package:codefusion/features/conversation/conversation_composer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late TextEditingController controller;
  var sent = 0;
  var queued = 0;
  var stopped = 0;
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
            onStop: working ? () => stopped++ : null,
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

  final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

  setUp(() {
    controller = TextEditingController();
    sent = 0;
    queued = 0;
    stopped = 0;
    removed.clear();
  });

  testWidgets('Stop shows only while a task runs, and stops it', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Stop'), findsNothing);

    await pump(tester, working: true);
    expect(find.text('Stop'), findsOneWidget);
    await tester.tap(find.text('Stop'));
    expect(stopped, 1);
    expect(sent, 0);
    // The cursor stays in the box.
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    expect(field.widget.focusNode.hasFocus, isTrue);
  }, variant: mac);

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

  testWidgets('Command-V then Command-Enter sends the pasted text', (
    tester,
  ) async {
    // The clipboard answers late, as it does on a real Mac.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          return {'text': 'dictated words'};
        }
        if (call.method == 'Clipboard.hasStrings') return {'value': true};
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    String? textAtSend;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConversationComposer(
            controller: controller,
            attachedPaths: const [],
            pickers: const SizedBox.shrink(),
            onAttach: () {},
            onRemoveAttachment: (_) {},
            onSubmit: () => textAtSend = controller.text,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pump();

    // The macro key's exact sequence from the live app: ⌘V, then ⌘↩ at once.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    expect(textAtSend, isNull, reason: 'send waits for the paste');

    await tester.pump(const Duration(milliseconds: 100));
    expect(textAtSend, 'dictated words');
  }, variant: mac);

  testWidgets('desktop puts the cursor in the box without a tap', (
    tester,
  ) async {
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
          ),
        ),
      ),
    );
    await tester.pump();
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    expect(field.widget.focusNode.hasFocus, isTrue);

    // Typing works straight away, and so does the send shortcut.
    await tester.enterText(find.byType(TextField), 'hi');
    await chord(tester, [
      LogicalKeyboardKey.metaLeft,
    ], LogicalKeyboardKey.enter);
    expect(sent, 1);
  }, variant: mac);

  testWidgets('a phone does not grab focus (no surprise keyboard)', (
    tester,
  ) async {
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
          ),
        ),
      ),
    );
    await tester.pump();
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    expect(field.widget.focusNode.hasFocus, isFalse);

    // Focusing to type, then tapping Send, unfocuses on mobile so Android IME
    // composing/dictation ends cleanly and doesn't re-populate the cleared box.
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(field.widget.focusNode.hasFocus, isTrue);

    await tester.tap(find.text('Send'));
    await tester.pump();
    expect(sent, 1);
    expect(field.widget.focusNode.hasFocus, isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('clicking Send leaves the cursor in the text box', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'hello');
    await tester.tap(find.text('Send'));
    await tester.pump();

    expect(sent, 1);
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    expect(field.widget.focusNode.hasFocus, isTrue);

    // Typing and the keyboard shortcut still work after the click.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();
    expect(sent, 2);
  }, variant: mac);

  testWidgets(
    'Command-Enter sends when a model picker has focus, not the box',
    (tester) async {
      final picker = FocusNode();
      addTearDown(picker.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ConversationComposer(
              controller: controller,
              attachedPaths: const [],
              pickers: TextButton(
                focusNode: picker,
                onPressed: () {},
                child: const Text('model'),
              ),
              onAttach: () {},
              onRemoveAttachment: (_) {},
              onSubmit: () => sent++,
            ),
          ),
        ),
      );
      picker.requestFocus();
      await tester.pump();
      expect(picker.hasPrimaryFocus, isTrue);

      await chord(tester, [
        LogicalKeyboardKey.metaLeft,
      ], LogicalKeyboardKey.enter);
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
