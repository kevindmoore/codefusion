import 'dart:convert';

import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/presentation/home_screen.dart';
import 'package:codefusion/features/home/state/project_panels.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:codefusion/features/workspace/panel_rail.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signals/signals_flutter.dart';

import 'support/fake_host_client.dart';

/// A Host that keeps layouts.
class _LayoutHost extends FakeHostClient {
  _LayoutHost([Map<String, String>? layouts]) : layouts = layouts ?? {};

  final Map<String, String> layouts;
  bool failLoads = false;

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async {
    if (method == HostMethods.layoutGet) {
      if (failLoads) throw StateError('Host busy');
      return {'layoutJson': layouts[payload['id']]};
    }
    if (method == HostMethods.layoutSave) {
      layouts[payload['id']! as String] = payload['layoutJson']! as String;
      return const {'saved': true};
    }
    // As an older Host, so the first-run setup screen stays away.
    if (method == HostMethods.setupStatus) throw StateError('no setup');
    return super.request(method, payload);
  }
}

Set<String> _shown(ProjectPanels p) => PanelRail.visiblePanels(
  p.layout.value,
  p.maximized.value,
  minimized: p.minimized.value.toSet(),
);

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('ProjectPanels', () {
    late _LayoutHost host;
    late Signal<String?> project;

    ProjectPanels open({bool saves = true}) {
      final panels = ProjectPanels(host, project, saves: saves);
      addTearDown(panels.dispose);
      return panels;
    }

    setUp(() {
      host = _LayoutHost();
      project = signal<String?>('a');
    });

    test('a panel opened in one project stays out of the others', () async {
      final panels = open();
      await panels.load();
      panels.focus('runners');
      expect(_shown(panels), contains('runners'));

      project.value = 'b';
      expect(_shown(panels), contains('terminal'));
      expect(_shown(panels), isNot(contains('runners')));

      project.value = 'a';
      expect(_shown(panels), contains('runners'));
    });

    test('maximized, minimized and added panels are per project', () async {
      final panels = open();
      await panels.load();
      panels
        ..focus('memory')
        ..minimize('terminal')
        ..maximized.value = 'diff';

      project.value = 'b';
      expect(panels.maximized.value, isNull);
      expect(panels.minimized.value, isEmpty);
      expect(jsonEncode(panels.layout.value.toJson()), isNot(contains('mem')));

      project.value = 'a';
      expect(panels.maximized.value, 'diff');
      expect(panels.minimized.value, ['terminal']);
      expect(jsonEncode(panels.layout.value.toJson()), contains('memory'));
    });

    test('every project comes back after a restart', () async {
      final before = open();
      await before.load();
      before.focus('runners');
      project.value = 'b';
      before
        ..focus('files')
        ..minimize('changes');
      await _settle();
      before.dispose();

      final after = open();
      await after.load();
      expect(_shown(after), containsAll(['files', 'terminal']));
      expect(after.minimized.value, ['changes']);
      project.value = 'a';
      expect(_shown(after), containsAll(['conversation', 'runners']));
    });

    test('the narrow window has its own arrangement per project', () async {
      final panels = open()..isTablet = true;
      await panels.load();
      panels.focus('history');
      project.value = 'b';
      expect(_shown(panels), contains('projects'));
      project.value = 'a';
      expect(_shown(panels), contains('history'));
      panels.isTablet = false;
      expect(_shown(panels), contains('changes'));
    });

    test('resetting one project leaves the others alone', () async {
      final panels = open();
      await panels.load();
      panels.focus('runners');
      project.value = 'b';
      panels
        ..focus('logs')
        ..reset();
      expect(_shown(panels), contains('terminal'));
      project.value = 'a';
      expect(_shown(panels), contains('runners'));
    });

    test('the arrangement used before is kept, first tabs in front', () async {
      host.layouts[ProjectPanels.sharedId] = jsonEncode(
        const DockSplit(
          axis: Axis.horizontal,
          weights: [0.3, 0.7],
          children: [
            DockTabs(panelIds: ['projects']),
            DockTabs(panelIds: ['conversation', 'runners'], activeIndex: 1),
          ],
        ).toJson(),
      );
      final panels = open();
      await panels.load();
      expect(_shown(panels), {'projects', 'conversation'});
      expect((panels.layout.value as DockSplit).weights, [0.3, 0.7]);
    });

    test('saved views are never overwritten before they are read', () async {
      final first = open();
      await first.load();
      first.focus('runners');
      await _settle();
      first.dispose();
      final saved = host.layouts[ProjectPanels.viewsId];

      host.failLoads = true;
      project.value = 'b';
      final second = open();
      await second.load();
      second.focus('files');
      await _settle();
      expect(host.layouts[ProjectPanels.viewsId], saved);

      host.failLoads = false;
      second.focus('logs');
      await _settle();
      expect(_shown(second), containsAll(['files', 'logs']));
      project.value = 'a';
      expect(_shown(second), contains('runners'));
    });

    test('a phone saves nothing over the desktop', () async {
      final panels = open(saves: false);
      await panels.load();
      panels.focus('conversation');
      panels.focus('history');
      await _settle();
      expect(host.layouts, isEmpty);
    });

    test('an unreadable save falls back to the standard panels', () async {
      host.layouts[ProjectPanels.viewsId] = '{"a": {"desktop": 3}, "b": 1}';
      final panels = open();
      await panels.load();
      expect(_shown(panels), contains('conversation'));
    });
  });

  group('in the app', () {
    late _LayoutHost host;

    Future<WorkspaceStore> pumpApp(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await getIt.reset();
      final now = DateTime.utc(2026);
      host = _LayoutHost()
        ..projectList = [
          for (final id in ['alpha', 'beta'])
            Project(
              id: id,
              name: id,
              rootPath: '/tmp/$id',
              createdAt: now,
              updatedAt: now,
            ),
        ]
        ..conversations = {
          for (final id in ['alpha', 'beta'])
            id: [
              Conversation(
                id: '$id-chat',
                projectId: id,
                title: '$id chat',
                provider: ProviderKind.claudeCode,
                createdAt: now,
                updatedAt: now,
              ),
            ],
        };
      getIt.registerSingleton<HostClient>(host);
      final store = WorkspaceStore(host);
      getIt.registerSingleton<WorkspaceStore>(
        store,
        dispose: (s) => s.dispose(),
      );
      configureDependencies();
      HomeScreen.isMobileDevice = () => false;
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const App());
      await tester.pumpAndSettle();
      return store;
    }

    Finder panel(String id) => find.byKey(ValueKey('dock-panel-$id'));

    Finder rail(String label) =>
        find.descendant(of: find.byType(PanelRail), matching: find.text(label));

    testWidgets('App Runner stays with the project it was opened in', (
      tester,
    ) async {
      final store = await pumpApp(tester);
      await tester.tap(find.text('alpha').first);
      await tester.pumpAndSettle();
      await tester.tap(rail('Run'));
      await tester.tap(rail('Diff'));
      await tester.pumpAndSettle();
      expect(panel('runners'), findsOneWidget);
      expect(panel('diff'), findsOneWidget);

      await tester.tap(find.text('beta').first);
      await tester.pumpAndSettle();
      expect(store.selectedProjectId.value, 'beta');
      expect(panel('runners'), findsNothing);
      expect(panel('terminal'), findsOneWidget);
      expect(panel('conversation'), findsOneWidget);

      // Clicking the project brings back its panels, Diff included.
      await tester.tap(find.text('alpha').first);
      await tester.pumpAndSettle();
      expect(panel('runners'), findsOneWidget);
      expect(panel('diff'), findsOneWidget);

      // Clicking a chat shows that chat.
      await tester.tap(find.text('beta').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('alpha chat').first);
      await tester.pumpAndSettle();
      expect(panel('runners'), findsOneWidget);
      expect(panel('conversation'), findsOneWidget);
    });

    testWidgets('a resized panel keeps its size per project', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('alpha').first);
      await tester.pumpAndSettle();
      final before = tester.getSize(panel('projects')).width;
      final split = tester.getRect(find.byType(MultiSplitView).first);
      final edge = tester.getRect(panel('projects')).right;
      await tester.dragFrom(
        Offset(edge + 4, split.center.dy),
        const Offset(120, 0),
      );
      await tester.pumpAndSettle();
      final wide = tester.getSize(panel('projects')).width;
      expect(wide, greaterThan(before + 60));

      await tester.tap(rail('Run'));
      await tester.pumpAndSettle();
      expect(tester.getSize(panel('projects')).width, closeTo(wide, 1));

      await tester.tap(find.text('beta').first);
      await tester.pumpAndSettle();
      expect(tester.getSize(panel('projects')).width, closeTo(before, 1));

      await tester.tap(find.text('alpha').first);
      await tester.pumpAndSettle();
      expect(tester.getSize(panel('projects')).width, closeTo(wide, 1));
    });
  });
}
