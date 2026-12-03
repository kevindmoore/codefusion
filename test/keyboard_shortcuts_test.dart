import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/home/presentation/keyboard_shortcuts_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('KeyboardShortcutsDialog renders sections and closes', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showKeyboardShortcutsDialog(context),
              child: const Text('Open Shortcuts'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Shortcuts'));
    await tester.pumpAndSettle();

    expect(find.text('Keyboard Shortcuts'), findsOneWidget);
    expect(find.text('Send message to AI'), findsOneWidget);
    expect(find.text('Open Command Palette'), findsOneWidget);
    expect(find.text('Review Changes (Changed Files + Diff)'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    expect(find.text('Keyboard Shortcuts'), findsNothing);
  });
}
