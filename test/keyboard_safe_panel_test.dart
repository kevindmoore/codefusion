import 'package:codefusion/app/keyboard_safe_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // A chat-like panel in an ordinary Scaffold, as the app has it: a field at
  // the top of a tall column, buttons at the very bottom. The Scaffold
  // shrinks its body for the keyboard, like the real app.
  Widget panel({required bool pinBottom}) => MaterialApp(
    home: Scaffold(
      body: KeyboardSafePanel(
        pinBottom: pinBottom,
        child: Column(
          children: [
            const TextField(),
            const Spacer(),
            ElevatedButton(onPressed: () {}, child: const Text('Send')),
          ],
        ),
      ),
    ),
  );

  Future<double> sendBottomWithKeyboard(
    WidgetTester tester, {
    required bool pinBottom,
  }) async {
    tester.view.physicalSize = const Size(900, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(panel(pinBottom: pinBottom));
    await tester.tap(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 400);
    await tester.pumpAndSettle();
    return tester.getRect(find.text('Send')).bottom;
  }

  testWidgets('with pinBottom the buttons stay above the keyboard', (
    tester,
  ) async {
    final bottom = await sendBottomWithKeyboard(tester, pinBottom: true);
    // 700 tall window minus a 400 keyboard.
    expect(bottom, lessThanOrEqualTo(300));
  });

  testWidgets('without it the bottom row is left below the fold', (
    tester,
  ) async {
    final bottom = await sendBottomWithKeyboard(tester, pinBottom: false);
    expect(bottom, greaterThan(300));
  });
}
