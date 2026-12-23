import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/projects/projects_panel.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

/// A connected Host that turns down every project update.
class _RefusingHost extends FakeHostClient {
  @override
  Future<Project> updateProject(Project project) =>
      Future.error(StateError('Host said no'));
}

void main() {
  Project project(String id, String name, {bool later = false}) => Project(
    id: id,
    name: name,
    rootPath: '/tmp/$id',
    isLater: later,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );

  testWidgets('projects split into Active and Later, and move between them', (
    tester,
  ) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    store.projects.value = [
      project('a', 'Alpha App'),
      project('b', 'Beta Tool'),
      project('s', 'Someday Game', later: true),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProjectsPanel(store: store)),
      ),
    );

    expect(find.text('Active (2)'), findsOneWidget);
    expect(find.text('Later (1)'), findsOneWidget);
    expect(find.text('Alpha App'), findsOneWidget);
    expect(find.text('Someday Game'), findsNothing);

    await tester.tap(find.text('Later (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Someday Game'), findsOneWidget);
    expect(find.text('Alpha App'), findsNothing);

    // Back to Active, and set Beta aside.
    await tester.tap(find.text('Active (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Project Actions').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to Later'));
    await tester.pumpAndSettle();
    expect(find.text('Beta Tool'), findsNothing);
    expect(find.text('Active (1)'), findsOneWidget);
    expect(find.text('Later (2)'), findsOneWidget);
    expect(store.projects.value.firstWhere((p) => p.id == 'b').isLater, isTrue);

    // And bring it back with the menu.
    await tester.tap(find.text('Later (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Project Actions').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to Active'));
    await tester.pumpAndSettle();
    expect(find.text('Active (2)'), findsOneWidget);

    // Or with the row's own button; Active rows have none.
    expect(find.byTooltip('Move to Active'), findsOneWidget);
    await tester.tap(find.byTooltip('Move to Active'));
    await tester.pumpAndSettle();
    expect(find.text('Active (3)'), findsOneWidget);
    expect(find.text('Later (0)'), findsOneWidget);
    await tester.tap(find.text('Active (3)'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Move to Active'), findsNothing);
  });

  testWidgets('a move the Host could not save says so and stays put', (
    tester,
  ) async {
    final store = WorkspaceStore(_RefusingHost());
    store.projects.value = [project('a', 'Alpha App')];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProjectsPanel(store: store)),
      ),
    );
    await tester.tap(find.byTooltip('Project Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to Later'));
    await tester.pump();
    await tester.pump();

    expect(
      find.textContaining('Could not move "Alpha App" to Later'),
      findsOneWidget,
    );
    expect(store.projects.value.single.isLater, isFalse);
    expect(find.text('Active (1)'), findsOneWidget);
    // The message goes away by itself (its timer starts once it is shown).
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not move'), findsNothing);
  });

  test('the project opened first is the top of the Active tab', () {
    final later = project('m', 'Mastertech', later: true);
    final archived = project(
      'o',
      'Old',
      later: false,
    ).copyWith(isArchived: true);
    final active = project('c', 'codefusion');
    // The Host lists by name, so a Later project can come first.
    expect(
      WorkspaceStore.firstActiveProject([later, archived, active]),
      active,
    );
    // Nothing active: a Later project rather than an archived one.
    expect(WorkspaceStore.firstActiveProject([archived, later]), later);
    expect(WorkspaceStore.firstActiveProject([archived]), archived);
    expect(WorkspaceStore.firstActiveProject([]), isNull);
  });

  testWidgets('the tab counts follow the search', (tester) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    store.projects.value = [
      project('a', 'Alpha App'),
      project('s', 'Space Game', later: true),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProjectsPanel(store: store)),
      ),
    );
    await tester.enterText(find.byType(TextField), 'game');
    await tester.pumpAndSettle();
    expect(find.text('Active (0)'), findsOneWidget);
    expect(find.text('Later (1)'), findsOneWidget);
    expect(find.text('No projects match.'), findsOneWidget);
  });
}
