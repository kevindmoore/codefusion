import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/runners/runner_logs_panel.dart';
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
