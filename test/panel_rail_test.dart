import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/app_shortcuts.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/memory/memory_panel.dart';
import 'package:codefusion/features/settings/settings_panel.dart';
import 'package:codefusion/features/terminals/terminal_panel.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:codefusion/features/workspace/panel_rail.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _settingsTip = 'Settings (${AppShortcuts.hint(',')})';

void main() {
  setUp(() async {
    await getIt.reset();
    configureDependencies();
  });

  testWidgets('every panel has a rail button that brings it on screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const App());
    await tester.pumpAndSettle();

    final rail = find.byType(PanelRail);
    expect(rail, findsOneWidget);
    for (final title in [
      'Projects',
      'AI Conversation',
      'Terminal',
      'Memory',
      _settingsTip,
    ]) {
      expect(
        find.descendant(of: rail, matching: find.byTooltip(title)),
        findsOneWidget,
        reason: '$title is in the rail',
      );
    }
    // Each view is named, not only an icon.
    for (final label in ['Chat', 'Changes', 'Terminal', 'Settings']) {
      expect(
        find.descendant(of: rail, matching: find.text(label)),
        findsOneWidget,
        reason: '$label is labeled',
      );
    }

    // The Terminal shows from the start, under the conversation.
    expect(find.byType(TerminalPanel), findsOneWidget);

    expect(find.byType(MemoryPanel), findsNothing);
    await tester.tap(
      find.descendant(of: rail, matching: find.byTooltip('Memory')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MemoryPanel), findsOneWidget);

    // Settings opens in its own window, not as a docked tab.
    await tester.tap(
      find.descendant(of: rail, matching: find.byTooltip(_settingsTip)),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(SettingsPanel),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Close Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPanel), findsNothing);

    // The top bar has its own Settings button too.
    await tester.tap(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byTooltip(_settingsTip),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPanel), findsOneWidget);
  });

  test('the rail marks the active tab of each dock, or only the maximized', () {
    const layout = DockSplit(
      axis: Axis.horizontal,
      weights: [0.5, 0.5],
      children: [
        DockTabs(panelIds: ['projects']),
        DockTabs(panelIds: ['runners', 'terminal'], activeIndex: 1),
      ],
    );
    expect(PanelRail.visiblePanels(layout, null), {'projects', 'terminal'});
    expect(PanelRail.visiblePanels(layout, 'diff'), {'diff'});
  });
}
