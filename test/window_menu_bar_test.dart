import 'package:codefusion/app/app_shortcuts.dart';
import 'package:codefusion/app/window_menu_bar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  List<PlatformMenuItem> menus(List<String> hits) => [
    PlatformMenu(
      label: '&File',
      menus: [
        const PlatformProvidedMenuItem(
          type: PlatformProvidedMenuItemType.about,
        ),
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: '&Open',
              shortcut: AppShortcuts.primary(LogicalKeyboardKey.keyO),
              onSelected: () => hits.add('open'),
            ),
          ],
        ),
        PlatformMenuItem(label: 'E&xit', onSelected: () => hits.add('exit')),
      ],
    ),
  ];

  test('groups become dividers and macOS-only items are dropped', () {
    final file = WindowMenuBar.menuWidgetsFor(menus([])).single;
    expect(file, isA<SubmenuButton>());
    final children = (file as SubmenuButton).menuChildren;
    expect(children.map((w) => w.runtimeType).toList(), [
      MenuItemButton,
      Divider,
      MenuItemButton,
    ]);
  });

  testWidgets('menus open and run their items, with Ctrl hints', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final hits = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              WindowMenuBar(menus: menus(hits)),
              const Focus(autofocus: true, child: SizedBox()),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('File'));
    await tester.pumpAndSettle();
    expect(find.text('Ctrl+O'), findsOneWidget);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(hits, ['open']);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Alt accelerators open a menu', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final hits = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              WindowMenuBar(menus: menus(hits)),
              const Focus(autofocus: true, child: SizedBox()),
            ],
          ),
        ),
      ),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.pump(); // Holding Alt registers the accelerators.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF, character: 'f');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(find.text('Exit'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });
}
