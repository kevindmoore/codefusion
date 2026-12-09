import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/presentation/home_screen.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(() async {
    await getIt.reset();
    configureDependencies();
  });

  Future<void> pumpAt(
    WidgetTester tester,
    Size window, {
    bool mobile = false,
  }) async {
    HomeScreen.isMobileDevice = () => mobile;
    addTearDown(() => HomeScreen.isMobileDevice = () => false);
    tester.view.physicalSize = window;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();
  }

  group('on a phone or tablet', () {
    for (final (name, size) in const [
      ('unfolded Fold', Size(930, 700)),
      ('large tablet', Size(1400, 1000)),
    ]) {
      testWidgets('$name uses bottom navigation, never the dock', (
        tester,
      ) async {
        await pumpAt(tester, size, mobile: true);

        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.text('AI Conversation'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('a phone has no App Runner, Runner Logs or Diagnostics', (
    tester,
  ) async {
    await pumpAt(tester, const Size(475, 750), mobile: true);

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();

    expect(find.text('Memory'), findsOneWidget);
    expect(find.text('App Runner'), findsNothing);
    expect(find.text('Runner Logs'), findsNothing);
    expect(find.text('Diagnostics'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a narrow desktop window still offers them under More', (
    tester,
  ) async {
    await pumpAt(tester, const Size(475, 750));

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();

    expect(find.text('App Runner'), findsOneWidget);
    expect(find.text('Runner Logs'), findsOneWidget);
    expect(find.text('Diagnostics'), findsOneWidget);
  });

  testWidgets('the keyboard hides the bottom bar so Send stays visible', (
    tester,
  ) async {
    await pumpAt(tester, const Size(475, 750), mobile: true);
    addTearDown(tester.view.resetViewInsets);
    expect(find.byType(NavigationBar), findsOneWidget);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('on the desktop', () {
    testWidgets('a narrow window gets two wide columns', (tester) async {
      await pumpAt(tester, const Size(900, 800));

      // Conversation gets most of the width; projects and changes are tabs
      // in one right-hand column. (The side bar also says "Projects".)
      Finder docked(String text) => find
          .descendant(
            of: find.byType(DockingWorkspace),
            matching: find.text(text),
          )
          .first;
      final conversation = tester.getRect(docked('AI Conversation'));
      final projects = tester.getRect(docked('Projects'));
      expect(conversation.left, lessThan(450));
      expect(projects.left, greaterThan(450));
      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets('a wide window keeps the three-column layout', (tester) async {
      await pumpAt(tester, const Size(1440, 900));

      final projects = tester.getRect(find.text('Projects').first);
      final conversation = tester.getRect(find.text('AI Conversation').first);
      expect(projects.left, lessThan(conversation.left));
      expect(find.text('Changed Files'), findsOneWidget);
    });
  });
}
