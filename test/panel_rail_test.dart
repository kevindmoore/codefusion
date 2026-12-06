import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/settings/settings_panel.dart';
import 'package:codefusion/features/terminals/terminal_panel.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:codefusion/features/workspace/panel_rail.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
      'Settings',
    ]) {
      expect(
        find.descendant(of: rail, matching: find.byTooltip(title)),
        findsOneWidget,
        reason: '$title is in the rail',
      );
    }

    expect(find.byType(TerminalPanel), findsNothing);
    await tester.tap(
      find.descendant(of: rail, matching: find.byTooltip('Terminal')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TerminalPanel), findsOneWidget);

    await tester.tap(
      find.descendant(of: rail, matching: find.byTooltip('Settings')),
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
