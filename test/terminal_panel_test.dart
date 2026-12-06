import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/terminals/terminal_panel.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

WorkspaceStore _store({bool connected = true}) {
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
  store.isConnected.value = connected;
  return store;
}

HostEnvelope _event(String method, Map<String, Object?> payload) =>
    HostEnvelope(
      type: HostEnvelopeType.event,
      method: method,
      payload: payload,
    );

HostEnvelope _output(String id, String data) =>
    _event(HostMethods.eventTerminalOutput, {'terminalId': id, 'data': data});

const _shell = TerminalInfo(
  id: 't1',
  projectId: 'p1',
  workingDirectory: '/tmp/demo',
);

Future<void> _pump(WidgetTester tester, WorkspaceStore store) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: TerminalPanel(store: store)),
    ),
  );
  await tester.pump();
}

void main() {
  test('output draws on the shell\'s screen and an exit is marked', () {
    final terminals = _store().terminals;
    terminals.sessions.value = [_shell];

    expect(terminals.applyEvent(_output('t1', 'hello\r\n')), isTrue);
    expect(terminals.screenFor('t1').buffer.getText(), contains('hello'));

    terminals.applyEvent(
      _event(HostMethods.eventTerminalExit, {
        'terminalId': 't1',
        'exitCode': 3,
      }),
    );
    expect(terminals.sessions.value.single.isRunning, isFalse);
    expect(
      terminals.screenFor('t1').buffer.getText(),
      contains('[Process exited with code 3]'),
    );

    // Not a terminal event: left for the runner handling.
    expect(
      terminals.applyEvent(
        _event(HostMethods.eventRunnerStatus, {'runnerId': 'r1'}),
      ),
      isFalse,
    );
  });

  test('a closed shell\'s last output does not bring it back', () async {
    final terminals = _store(connected: false).terminals;
    terminals.sessions.value = [_shell];
    terminals.selectedId.value = 't1';
    terminals.screenFor('t1');

    await terminals.close('t1');
    terminals.applyEvent(_output('t1', 'late output'));
    terminals.applyEvent(
      _event(HostMethods.eventTerminalExit, {
        'terminalId': 't1',
        'exitCode': 0,
      }),
    );

    expect(terminals.sessions.value, isEmpty);
    expect(terminals.selectedId.value, isNull);
    expect(terminals.screenFor('t1').buffer.getText().trim(), isEmpty);
  });

  testWidgets('asks to connect first, then offers to open a terminal', (
    tester,
  ) async {
    final store = _store(connected: false);
    await _pump(tester, store);
    expect(
      find.text('Connect to the Host to open a terminal.'),
      findsOneWidget,
    );

    store.isConnected.value = true;
    await tester.pump();
    expect(find.text('Open Terminal'), findsOneWidget);
    expect(find.text('/tmp/demo'), findsOneWidget);
  });

  testWidgets('shows a tab per shell of this project and closes one', (
    tester,
  ) async {
    final store = _store();
    final terminals = store.terminals;
    terminals.sessions.value = [
      _shell,
      const TerminalInfo(
        id: 't2',
        projectId: 'p1',
        workingDirectory: '/tmp/demo',
        exitCode: 0,
      ),
      const TerminalInfo(
        id: 'other',
        projectId: 'p2',
        workingDirectory: '/tmp/other',
      ),
    ];
    terminals.selectedId.value = 't1';
    await _pump(tester, store);

    expect(find.text('Terminal 1'), findsOneWidget);
    expect(find.text('Terminal 2 (exited)'), findsOneWidget);
    expect(find.text('Terminal 3'), findsNothing);
    expect(find.byType(TerminalView), findsOneWidget);

    await tester.tap(find.byTooltip('Close terminal').first);
    await tester.pump();
    expect(find.text('Terminal 1'), findsNothing);
    expect(terminals.selectedId.value, 't2');
    expect(terminals.sessions.value.map((s) => s.id), ['t2', 'other']);
  });
}
