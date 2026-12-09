import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/runners/runner_logs_panel.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('RunnerLogsPanel switches between Runner Output and Host Log', (
    tester,
  ) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:7420')));
    addTearDown(store.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: RunnerLogsPanel(
            store: store,
            hostLogLoader: () async => (
              path: '/host/.codefusion/host.log',
              exists: true,
              lines: const ['Host started on 127.0.0.1:7420', 'Line 2'],
            ),
          ),
        ),
      ),
    );

    expect(find.text('No runner logs yet.'), findsOneWidget);

    await tester.tap(find.text('Host Log'));
    await tester.pumpAndSettle();

    expect(find.text('Host started on 127.0.0.1:7420'), findsOneWidget);
    expect(find.text('Line 2'), findsOneWidget);
  });

  testWidgets(
    'Runner Output shows only the picked runner and follows a new run',
    (tester) async {
      final store = WorkspaceStore(
        HostClient(Uri.parse('ws://127.0.0.1:1/ws')),
      );
      addTearDown(store.dispose);
      store.selectedProjectId.value = 'p1';
      store.runnersByProject.value = {
        'p1': const [
          RunnerConfig(
            id: 'r1',
            projectId: 'p1',
            name: 'Phone',
            executable: 'flutter',
            arguments: ['run'],
            moduleId: 'flutter',
          ),
          RunnerConfig(
            id: 'r2',
            projectId: 'p1',
            name: 'Tablet',
            executable: 'flutter',
            arguments: ['run'],
            moduleId: 'flutter',
          ),
        ],
      };
      void log(String id, String line) => store.applyRunnerEvent(
        HostEnvelope(
          type: HostEnvelopeType.event,
          method: HostMethods.eventRunnerLog,
          payload: ProcessLogEvent(
            processId: id,
            isError: false,
            line: line,
            timestamp: DateTime.now().toUtc(),
          ).toJson(),
        ),
      );
      void running(String id) => store.applyRunnerEvent(
        HostEnvelope(
          type: HostEnvelopeType.event,
          method: HostMethods.eventRunnerStatus,
          payload: {'runnerId': id, 'status': 'running'},
        ),
      );

      running('r1');
      log('r1', 'phone output');
      log('r1:analyze', 'No issues found');

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(body: RunnerLogsPanel(store: store)),
        ),
      );
      await tester.pump();

      expect(find.text('phone output'), findsOneWidget);
      expect(find.text('[analyze] No issues found'), findsOneWidget);

      // Starting another runner switches the panel to its output.
      running('r2');
      await tester.pump();
      expect(find.text('phone output'), findsNothing);
      expect(find.text('No output from Tablet yet.'), findsOneWidget);
      log('r2', 'tablet output');
      await tester.pump();
      expect(find.text('tablet output'), findsOneWidget);

      // Picking the first runner shows its output again.
      await tester.tap(find.byKey(const ValueKey('runner-log-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Phone (running)').last);
      await tester.pumpAndSettle();
      expect(find.text('phone output'), findsOneWidget);
      expect(find.text('tablet output'), findsNothing);

      // Clear only clears the shown runner.
      await tester.tap(find.text('Clear'));
      await tester.pump();
      expect(store.runnerLogs.value.map((l) => l.line), ['tablet output']);
    },
  );

  testWidgets('RunnerLogsPanel reports a missing Host log path from the Host', (
    tester,
  ) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:7420')));
    addTearDown(store.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: RunnerLogsPanel(
            store: store,
            hostLogLoader: () async => (
              path: '/host/.codefusion/host.log',
              exists: false,
              lines: const <String>[],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Host Log'));
    await tester.pumpAndSettle();

    expect(find.textContaining('/host/.codefusion/host.log'), findsOneWidget);
  });
}
