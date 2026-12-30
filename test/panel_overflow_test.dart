import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/presentation/workspace_panel_registry.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// Shows every tool window in boxes as small as a docked panel gets in a
/// split (half-screen) desktop window, with content that has long names,
/// paths and output, and fails listing every layout overflow found.
void main() {
  setUp(() async {
    await getIt.reset();
    configureDependencies();
  });

  // A narrow side panel, a short bottom panel, both at once, and a split
  // shorter than the dock's minimum height (so the panel scrolls).
  const sizes = [
    Size(240, 600),
    Size(600, 160),
    Size(240, 220),
    Size(400, 120),
  ];

  // Every panel in buildWorkspacePanelRegistry.
  const ids = [
    'projects',
    'conversation',
    'changes',
    'diff',
    'files',
    'history',
    'runners',
    'logs',
    'terminal',
    'diagnostics',
    'memory',
    'settings',
  ];

  test('every panel is checked', () {
    final store = WorkspaceStore(getIt<WorkspaceStore>().client);
    expect(
      buildWorkspacePanelRegistry(store: store, focusPanel: (_) {}).keys,
      unorderedEquals(ids),
    );
  });

  testWidgets('a narrow dock with several tabs fits', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = getIt<WorkspaceStore>();
    _seedStore(store);
    final overflows = await _overflowsDuring((_) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 240,
                height: 400,
                child: DockingWorkspace(
                  layoutSignal: signal<DockNode>(
                    const DockTabs(
                      panelIds: ['changes', 'files', 'history', 'logs'],
                      activeIndex: 0,
                    ),
                  ),
                  maximizedPanelId: signal<String?>(null),
                  registry: buildWorkspacePanelRegistry(
                    store: store,
                    focusPanel: (_) {},
                  ),
                  onMinimizePanel: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox());
    });
    expect(overflows, isEmpty, reason: overflows.join('\n'));
  });

  for (final id in ids) {
    testWidgets('the $id panel fits small docks', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = getIt<WorkspaceStore>();
      _seedStore(store);
      final panel = buildWorkspacePanelRegistry(
        store: store,
        focusPanel: (_) {},
      )[id]!;

      final overflows = await _overflowsDuring((setWhere) async {
        for (final size in sizes) {
          setWhere('${size.width.toInt()}x${size.height.toInt()}');
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox.fromSize(
                    size: size,
                    // As the dock shows it: a short split scrolls.
                    child: Builder(
                      builder: (context) =>
                          DockingWorkspace.panelBody(context, panel),
                    ),
                  ),
                ),
              ),
            ),
          );
          // Panels poll the Host; a few frames is enough to lay out.
          for (var i = 0; i < 5; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
        }
        await tester.pumpWidget(const SizedBox());
      });
      expect(
        overflows,
        isEmpty,
        reason: 'Overflows in ${panel.title}:\n${overflows.join('\n')}',
      );
    });
  }
}

/// The layout overflows reported while [body] runs, each labelled with what
/// [body] last passed to its callback and the source line that overflowed.
/// Other errors fail the test as usual.
Future<List<String>> _overflowsDuring(
  Future<void> Function(void Function(String where) setWhere) body,
) async {
  final overflows = <String>[];
  final original = FlutterError.onError;
  var where = '';
  FlutterError.onError = (details) {
    final message = details.exceptionAsString();
    if (message.contains('overflowed')) {
      // The widget that overflowed, e.g. "lib/features/x.dart:12".
      final source = RegExp(r'codefusion/(lib/[\w/]+\.dart:\d+)')
          .firstMatch(details.toString())
          ?.group(1);
      overflows.add('$where: ${message.split('\n').first} at ${source ?? '?'}');
    } else {
      original?.call(details);
    }
  };
  try {
    await body((w) => where = w);
  } finally {
    FlutterError.onError = original;
  }
  return overflows;
}

void _seedStore(WorkspaceStore store) {
  final now = DateTime.now().toUtc();
  store.projects.value = [
    Project(
      id: 'p1',
      name: 'a_project_with_a_fairly_long_name',
      rootPath:
          r'C:\Users\someone\Projects\FlutterApps\a_project_with_a_long_path',
      createdAt: now,
      updatedAt: now,
    ),
  ];
  store.conversationsByProject.value = {
    'p1': [
      Conversation(
        id: 'c1',
        projectId: 'p1',
        title: 'Wire the reranker into retrieval behind a setting',
        model: 'sonnet',
        effort: 'medium',
        createdAt: now,
        updatedAt: now,
      ),
    ],
  };
  store.selectedProjectId.value = 'p1';
  store.selectedConversationId.value = 'c1';
  store.messagesByConversation.value = {
    'c1': const [
      ChatEntry(
        id: 'm1',
        role: 'user',
        text: 'Add a focused test for score ordering in the reranker.',
      ),
      ChatEntry(
        id: 'm2',
        role: 'tool',
        text: 'Bash: dart test test/retrieval/reranker_test.dart',
      ),
      ChatEntry(
        id: 'm3',
        role: 'assistant',
        text:
            'Done. See lib/retrieval/cross_encoder.dart:42 for the scoring.\n'
            '```dart\nfinal scored = await _crossEncoder.score(query, '
            'candidates.map((c) => c.text).toList());\n```',
      ),
    ],
  };
  store.changedFiles.value = const [
    GitChangedFile(
      path: 'lib/features/some/deeply/nested/folder/a_long_file_name.dart',
      status: 'M',
      additions: 120,
      deletions: 48,
    ),
    GitChangedFile(
      path: 'test/a_new_test_file.dart',
      status: '?',
      additions: 54,
      deletions: 0,
    ),
  ];
  store.flutterDevices.value = const [
    TargetDeviceInfo(id: 'chrome', name: 'Chrome', targetPlatform: 'web'),
  ];
  store.runnersByProject.value = {
    'p1': const [
      RunnerConfig(
        id: 'r1',
        projectId: 'p1',
        name: 'Dev app with a long configuration name',
        executable: 'flutter',
        arguments: ['run', '--machine', '-d', 'chrome'],
        moduleId: 'flutter',
      ),
    ],
  };
  store.runnerStatuses.value = {'r1': ProcessStatus.running};
  store.runnerLogs.value = [
    for (var i = 0; i < 30; i++)
      ProcessLogEvent(
        processId: 'r1',
        isError: i.isOdd,
        line: 'line $i: http://localhost:51234/some/long/devtools/path/',
        timestamp: now,
      ),
  ];
}
