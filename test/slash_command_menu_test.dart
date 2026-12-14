import 'package:codefusion/features/conversation/slash_command_menu.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _commands = [
  SlashCommand(
    name: 'compact',
    description: 'Free up context',
    argumentHint: '<instructions>',
  ),
  SlashCommand(name: 'context', description: 'Show context usage'),
  SlashCommand(name: 'init', description: 'Make CLAUDE.md'),
  SlashCommand(name: 'security-review', description: 'Review security'),
];

void main() {
  late TextEditingController controller;
  late int loads;

  Future<void> pump(WidgetTester tester, {String key = 'claude|/p'}) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: SlashCommandMenu(
                controller: controller,
                commandsKey: key,
                loadCommands: () async {
                  loads++;
                  return _commands;
                },
                child: TextField(controller: controller, autofocus: true),
              ),
            ),
          ),
        ),
      );

  setUp(() {
    controller = TextEditingController();
    loads = 0;
  });

  testWidgets('typing / lists the commands, filtered as you type', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byKey(const Key('slash-command-menu')), findsNothing);
    expect(loads, 0, reason: 'nothing is asked before a / is typed');

    await tester.enterText(find.byType(TextField), '/');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slash-command-menu')), findsOneWidget);
    expect(find.textContaining('/compact'), findsOneWidget);
    expect(find.textContaining('/init'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '/co');
    await tester.pumpAndSettle();
    expect(find.textContaining('/compact'), findsOneWidget);
    expect(find.textContaining('/context'), findsOneWidget);
    expect(find.textContaining('/init'), findsNothing);
    expect(loads, 1, reason: 'the list is loaded once');

    // Contains-matches follow prefix matches.
    await tester.enterText(find.byType(TextField), '/review');
    await tester.pumpAndSettle();
    expect(find.textContaining('/security-review'), findsOneWidget);

    // Once arguments start, the list goes.
    await tester.enterText(find.byType(TextField), '/compact keep');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slash-command-menu')), findsNothing);
  });

  testWidgets('arrows choose and Tab fills the command in', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), '/co');
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(controller.text, '/context ');
    expect(controller.selection.baseOffset, controller.text.length);
    expect(find.byKey(const Key('slash-command-menu')), findsNothing);
  });

  testWidgets('Enter fills in, a click fills in, Esc hides', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), '/in');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(controller.text, '/init ');

    await tester.enterText(find.byType(TextField), '/sec');
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('/security-review'));
    await tester.pumpAndSettle();
    expect(controller.text, '/security-review ');

    await tester.enterText(find.byType(TextField), '/c');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slash-command-menu')), findsNothing);
    expect(controller.text, '/c');

    // Typing again brings it back.
    await tester.enterText(find.byType(TextField), '/co');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slash-command-menu')), findsOneWidget);
  });

  testWidgets('no match or no commands shows nothing', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), '/zzz');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slash-command-menu')), findsNothing);

    await tester.enterText(find.byType(TextField), '/usr/bin');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('slash-command-menu')), findsNothing);
  });

  testWidgets('another provider loads its own list', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), '/');
    await tester.pumpAndSettle();
    expect(loads, 1);

    await pump(tester, key: 'codex|/p');
    await tester.pumpAndSettle();
    expect(loads, 2);
  });
}
