import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/presentation/home_screen.dart';
import 'package:codefusion/features/workspace/dock_header_bar.dart';
import 'package:codefusion/features/workspace/dock_layout_ops.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:codefusion/features/workspace/minimized_panels_bar.dart';
import 'package:codefusion/features/workspace/panel_rail.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

void main() {
  setUp(() async {
    await getIt.reset();
    configureDependencies();
  });

  group('visibleDockLayout', () {
    test('hides minimized panels and collapses empty splits', () {
      const layout = DockSplit(
        axis: Axis.horizontal,
        weights: [0.3, 0.7],
        children: [
          DockTabs(panelIds: ['projects']),
          DockTabs(panelIds: ['conversation', 'diff']),
        ],
      );

      final visible = visibleDockLayout(layout, {'projects'}) as DockTabs;
      expect(visible.panelIds, ['conversation', 'diff']);

      final allHidden = visibleDockLayout(layout, {
        'projects',
        'conversation',
        'diff',
      });
      expect(allHidden, isNull);
    });

    test('PanelRail.visiblePanels excludes minimized panels', () {
      const layout = DockSplit(
        axis: Axis.horizontal,
        weights: [0.5, 0.5],
        children: [
          DockTabs(panelIds: ['projects']),
          DockTabs(panelIds: ['conversation', 'diff'], activeIndex: 0),
        ],
      );

      expect(PanelRail.visiblePanels(layout, null, minimized: {'projects'}), {
        'conversation',
      });
      expect(
        PanelRail.visiblePanels(layout, 'projects', minimized: {'projects'}),
        {'conversation'},
      );
    });
  });

  group('Desktop minimize & bottom bar', () {
    testWidgets(
      'minimizing a panel hides it into the bottom bar and clicking restores it',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(const App());
        await tester.pumpAndSettle();

        // Nothing minimized yet: the bottom bar is collapsed.
        expect(find.text('Minimized'), findsNothing);

        // Minimize the Projects dock specifically.
        final projectsHeader = find.ancestor(
          of: find.descendant(
            of: find.byType(DockHeaderBar),
            matching: find.text('Projects'),
          ),
          matching: find.byType(DockHeaderBar),
        );
        await tester.tap(
          find.descendant(
            of: projectsHeader,
            matching: find.byTooltip('Minimize Panel'),
          ),
        );
        await tester.pumpAndSettle();

        final bar = find.byType(MinimizedPanelsBar);
        expect(
          find.descendant(of: bar, matching: find.text('Minimized')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: bar, matching: find.text('Projects')),
          findsOneWidget,
        );

        // Projects is no longer docked in DockingWorkspace.
        expect(
          find.descendant(
            of: find.byType(DockingWorkspace),
            matching: find.text('Projects'),
          ),
          findsNothing,
        );

        // Click the chip in the bottom bar to restore Projects.
        await tester.tap(find.byTooltip('Restore Projects'));
        await tester.pumpAndSettle();

        expect(find.text('Minimized'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(DockingWorkspace),
            matching: find.text('Projects'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'minimizing a maximized panel exits maximize and adds it to the bottom bar',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(const App());
        await tester.pumpAndSettle();

        // Maximize the Projects panel specifically.
        final projectsHeader = find.ancestor(
          of: find.descendant(
            of: find.byType(DockHeaderBar),
            matching: find.text('Projects'),
          ),
          matching: find.byType(DockHeaderBar),
        );
        await tester.tap(
          find.descendant(
            of: projectsHeader,
            matching: find.byTooltip('Maximize Panel'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byTooltip('Restore Panel'), findsOneWidget);

        // Minimize it while maximized.
        await tester.tap(find.byTooltip('Minimize Panel'));
        await tester.pumpAndSettle();

        expect(find.byTooltip('Restore Panel'), findsNothing);
        expect(find.byTooltip('Restore Projects'), findsOneWidget);
      },
    );

    testWidgets('minimizing all panels shows Restore All and restores them', (
      tester,
    ) async {
      final layout = signal<DockNode>(const DockTabs(panelIds: ['a', 'b']));
      final maximized = signal<String?>(null);
      final minimized = signal<List<String>>([]);
      final registry = {
        'a': WorkspacePanelDescriptor(
          id: 'a',
          title: 'Alpha',
          label: 'Alpha',
          icon: Icons.looks_one,
          builder: (_) => const Center(child: Text('Alpha Body')),
        ),
        'b': WorkspacePanelDescriptor(
          id: 'b',
          title: 'Beta',
          label: 'Beta',
          icon: Icons.looks_two,
          builder: (_) => const Center(child: Text('Beta Body')),
        ),
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Expanded(
                  child: DockingWorkspace(
                    layoutSignal: layout,
                    maximizedPanelId: maximized,
                    minimizedPanelIds: minimized,
                    onMinimizePanel: (id) =>
                        minimized.value = [...minimized.value, id],
                    onRestoreAllMinimized: () => minimized.value = const [],
                    registry: registry,
                  ),
                ),
                MinimizedPanelsBar(
                  minimizedPanelIds: minimized,
                  registry: registry,
                  onRestore: (id) => minimized.value = [
                    for (final x in minimized.value)
                      if (x != id) x,
                  ],
                  onRestoreAll: () => minimized.value = const [],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Minimize Alpha, then Beta.
      await tester.tap(find.byTooltip('Minimize Panel'));
      await tester.pumpAndSettle();
      expect(find.text('Beta Body'), findsOneWidget);

      await tester.tap(find.byTooltip('Minimize Panel'));
      await tester.pumpAndSettle();

      expect(find.text('All panels are minimized'), findsOneWidget);
      expect(find.text('Restore all'), findsOneWidget);

      await tester.tap(find.text('Restore all'));
      await tester.pumpAndSettle();

      expect(find.text('Alpha Body'), findsOneWidget);
      expect(find.text('Minimized'), findsNothing);
    });

    testWidgets(
      'mobile view does not show Minimize Panel or MinimizedPanelsBar',
      (tester) async {
        HomeScreen.isMobileDevice = () => true;
        addTearDown(() => HomeScreen.isMobileDevice = () => false);
        tester.view.physicalSize = const Size(930, 700);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(const App());
        await tester.pumpAndSettle();

        expect(find.byType(MinimizedPanelsBar), findsNothing);
        expect(find.byTooltip('Minimize Panel'), findsNothing);
      },
    );
  });
}
