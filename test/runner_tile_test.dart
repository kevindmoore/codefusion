import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/home/state/runner_start_tracker.dart';
import 'package:codefusion/features/runners/runner_panel.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

const _flutterRunner = RunnerConfig(
  id: 'r1',
  projectId: 'p1',
  name: 'Dev app',
  executable: 'flutter',
  arguments: ['run', '--machine', '-d', 'chrome'],
  moduleId: 'flutter',
);

WorkspaceStore _store() {
  final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
  final now = DateTime.now().toUtc();
  store.projects.value = [
    Project(
      id: 'p1',
      name: 'Demo',
      rootPath: '/tmp/demo',
      createdAt: now,
      updatedAt: now,
    ),
  ];
  store.selectedProjectId.value = 'p1';
  store.runnersByProject.value = {
    'p1': const [_flutterRunner],
  };
  return store;
}

ProcessLogEvent _log(String id, String line, {bool error = false}) =>
    ProcessLogEvent(
      processId: id,
      isError: error,
      line: line,
      timestamp: DateTime.now().toUtc(),
    );

Future<void> _pump(WidgetTester tester, WorkspaceStore store) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: RunnerPanel(store: store)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows analyze/test results and the app address', (tester) async {
    final store = _store();
    store.runnerStatuses.value = {
      'r1': ProcessStatus.running,
      'r1:analyze': ProcessStatus.completed,
      'r1:test': ProcessStatus.failed,
    };
    store.runnerLogs.value = [
      _log('r1', 'App URL: http://localhost:5000/'),
      _log('other', 'http://localhost:9999'),
      _log('r1:test', 'flutter test finished with exit code 1.', error: true),
    ];
    await _pump(tester, store);

    expect(find.text('Analyze passed'), findsOneWidget);
    expect(find.text('Test failed'), findsOneWidget);
    expect(find.text('http://localhost:5000/'), findsOneWidget);
    expect(find.textContaining('9999'), findsNothing);
    expect(find.byTooltip('Hot Reload'), findsOneWidget);
    expect(find.byTooltip('Run'), findsNothing);
  });

  // A split window makes the panel this narrow.
  for (final width in [200.0, 260.0, 320.0, 600.0]) {
    testWidgets('fits a ${width.toInt()}px wide panel', (tester) async {
      final store = _store();
      store.flutterDevices.value = const [
        TargetDeviceInfo(id: 'chrome', name: 'Chrome', targetPlatform: 'web'),
        TargetDeviceInfo(
          id: 'windows',
          name: 'Windows',
          targetPlatform: 'windows-x64',
        ),
      ];
      store.runnerStatuses.value = {
        'r1': ProcessStatus.running,
        'r1:analyze': ProcessStatus.running,
        'r1:test': ProcessStatus.failed,
      };
      store.runnerLogs.value = [
        _log('r1', 'App URL: http://localhost:51234/some/long/devtools/path/'),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: width, child: RunnerPanel(store: store)),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      // Still reachable, as an icon when narrow.
      expect(
        width < 420
            ? find.byTooltip('New Runner')
            : find.text('New Runner'),
        findsOneWidget,
      );
    });
  }

  testWidgets('shows progress from Run until the app has started', (
    tester,
  ) async {
    final store = _store();
    await _pump(tester, store);
    expect(find.byTooltip('Run'), findsOneWidget);

    store.runnerStatuses.value = {'r1': ProcessStatus.running};
    store.runnerStart.begin('r1', isFlutter: true);
    await tester.pump();

    expect(find.byTooltip('Starting…'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.textContaining('starting…'), findsOneWidget);
    expect(find.byTooltip('Run'), findsNothing);
    expect(find.byTooltip('Hot Reload'), findsNothing);
    expect(find.byTooltip('Stop'), findsOneWidget);

    store.applyRunnerEvent(
      HostEnvelope(
        type: HostEnvelopeType.event,
        method: HostMethods.eventRunnerLog,
        payload: _log('r1', 'App started. Hot reload is ready.').toJson(),
      ),
    );
    await tester.pump();

    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.byTooltip('Hot Reload'), findsOneWidget);
  });

  test('a start ends on a local address, on failure, or at the time limit', () {
    final tracker = RunnerStartTracker(otherLimit: Duration.zero);
    tracker.begin('web', isFlutter: false);
    tracker.onLog(_log('web', 'compiling…'));
    expect(tracker.isStarting('web'), isTrue);
    tracker.onLog(_log('web', 'ready on http://localhost:5173/'));
    expect(tracker.isStarting('web'), isFalse);

    tracker.begin('job', isFlutter: false);
    tracker.onStatus('job', ProcessStatus.failed);
    expect(tracker.isStarting('job'), isFalse);

    // Flutter ignores a local address; only "App started" ends it.
    tracker.begin('app', isFlutter: true);
    tracker.onLog(_log('app', 'App URL: http://localhost:5000/'));
    expect(tracker.isStarting('app'), isTrue);
    tracker.dispose();
  });

  test('a quiet runner stops showing progress after the limit', () async {
    final tracker = RunnerStartTracker(otherLimit: Duration.zero);
    tracker.begin('quiet', isFlutter: false);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(tracker.isStarting('quiet'), isFalse);
  });

  testWidgets('a failed action is shown instead of disappearing', (
    tester,
  ) async {
    final store = _store();
    await _pump(tester, store);

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run flutter analyze'));
    await tester.pumpAndSettle();

    expect(find.text('Not connected to the Host.'), findsOneWidget);
  });

  testWidgets('Delete asks first, then removes the runner and its output', (
    tester,
  ) async {
    final store = _store();
    store.runnerLogs.value = [_log('r1', 'hello'), _log('r1:analyze', 'x')];
    store.runnerStatuses.value = {'r1:analyze': ProcessStatus.completed};
    await _pump(tester, store);

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete run configuration?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(store.runnersByProject.value['p1'], isEmpty);
    expect(store.runnerLogs.value, isEmpty);
    expect(store.runnerStatuses.value, isEmpty);
    expect(find.text('No run configurations yet.'), findsOneWidget);
  });

  testWidgets('a required field must be filled before saving', (tester) async {
    final store = _store();
    store.runnersByProject.value = {'p1': const []};
    store.modules.value = const [
      DevelopmentModuleDefinition(
        id: 'custom',
        name: 'Custom Process Runner',
        description: '',
        fields: [
          ModuleFieldSchema(
            key: 'executable',
            label: 'Executable',
            type: ModuleFieldType.text,
            required: true,
          ),
          ModuleFieldSchema(
            key: 'arguments',
            label: 'Arguments',
            type: ModuleFieldType.argumentList,
          ),
        ],
      ),
    ];
    await _pump(tester, store);

    await tester.tap(find.text('New Runner'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Runner'));
    await tester.pumpAndSettle();
    expect(find.text('Executable is required'), findsOneWidget);
    expect(store.runnersByProject.value['p1'], isEmpty);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Executable *'),
      'npm',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Arguments'),
      'run "dev server"',
    );
    await tester.tap(find.text('Save Runner'));
    await tester.pumpAndSettle();

    final saved = store.runnersByProject.value['p1']!.single;
    expect(saved.executable, 'npm');
    expect(saved.arguments, ['run', 'dev server']);
    expect(saved.workingDirectory, '/tmp/demo');
  });

  test('re-running a runner clears the previous run\'s output', () {
    final store = _store();
    store.runnerStatuses.value = {'r1': ProcessStatus.cancelled};
    store.runnerLogs.value = [
      _log('r1', 'old error', error: true),
      _log('r1:analyze', 'analyze output'),
      _log('other', 'unrelated'),
    ];
    HostEnvelope status(String s) => HostEnvelope(
      type: HostEnvelopeType.event,
      method: HostMethods.eventRunnerStatus,
      payload: {'runnerId': 'r1', 'status': s},
    );

    store.applyRunnerEvent(status('running'));
    expect(store.runnerLogs.value.map((l) => l.line), [
      'analyze output',
      'unrelated',
    ]);

    // New output of this run survives a repeated "running" status.
    store.applyRunnerEvent(
      HostEnvelope(
        type: HostEnvelopeType.event,
        method: HostMethods.eventRunnerLog,
        payload: _log('r1', 'fresh').toJson(),
      ),
    );
    store.applyRunnerEvent(status('running'));
    expect(store.runnerLogs.value.map((l) => l.line), contains('fresh'));
  });

  test('the runner log keeps only the newest lines', () {
    final store = _store();
    store.runnerLogs.value = [
      for (var i = 0; i < WorkspaceStore.maxRunnerLogLines; i++)
        _log('r1', 'line $i'),
    ];
    store.applyRunnerEvent(
      HostEnvelope(
        type: HostEnvelopeType.event,
        method: HostMethods.eventRunnerLog,
        payload: _log('r1', 'newest').toJson(),
      ),
    );
    final logs = store.runnerLogs.value;
    expect(logs, hasLength(WorkspaceStore.maxRunnerLogLines));
    expect(logs.first.line, 'line 1');
    expect(logs.last.line, 'newest');
  });
}
