import 'package:codefusion/app/app_shortcuts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('macOS uses Cmd and Apple key symbols', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final k = AppShortcuts.primary(LogicalKeyboardKey.keyK);
    expect((k.meta, k.control), (true, false));
    expect(AppShortcuts.keys('K'), ['⌘', 'K']);
    expect(AppShortcuts.hint('↩', shift: true), '⇧⌘↩');
    expect(AppShortcuts.controlLabel, '⌃');
  });

  test('Windows uses Ctrl and names the keys', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final k = AppShortcuts.primary(LogicalKeyboardKey.keyK, shift: true);
    expect((k.meta, k.control, k.shift), (false, true, true));
    expect(AppShortcuts.keys('K'), ['Ctrl', 'K']);
    expect(AppShortcuts.hint(','), 'Ctrl+,');
    expect(AppShortcuts.hint('↩', shift: true), 'Ctrl+Shift+Enter');
    expect(AppShortcuts.controlLabel, 'Ctrl');
  });

  test('bindingsFor collects shortcuts from menus, groups and items', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final hits = <String>[];
    final settings = AppShortcuts.primary(LogicalKeyboardKey.comma);
    final palette = AppShortcuts.primary(LogicalKeyboardKey.keyK);
    final bindings = AppShortcuts.bindingsFor([
      PlatformMenu(
        label: 'App',
        menus: [
          PlatformMenuItemGroup(
            members: [
              PlatformMenuItem(
                label: 'Settings',
                shortcut: settings,
                onSelected: () => hits.add('settings'),
              ),
            ],
          ),
          PlatformMenuItem(
            label: 'Palette',
            shortcut: palette,
            onSelected: () => hits.add('palette'),
          ),
          // No shortcut: not bound.
          PlatformMenuItem(label: 'Theme', onSelected: () => hits.add('x')),
        ],
      ),
    ]);
    expect(bindings.keys, [settings, palette]);
    bindings[palette]!();
    bindings[settings]!();
    expect(hits, ['palette', 'settings']);
  });

  testWidgets('menu shortcuts fire with Ctrl on Windows', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    var opened = 0;
    final menus = [
      PlatformMenu(
        label: 'App',
        menus: [
          PlatformMenuItem(
            label: 'Palette',
            shortcut: AppShortcuts.primary(LogicalKeyboardKey.keyK),
            onSelected: () => opened++,
          ),
        ],
      ),
    ];
    await tester.pumpWidget(
      CallbackShortcuts(
        bindings: AppShortcuts.bindingsFor(menus),
        child: const Focus(autofocus: true, child: SizedBox()),
      ),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(opened, 1);
    debugDefaultTargetPlatformOverride = null;
  });
}
