import 'dart:convert';
import 'dart:io';

import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/terminals/terminal_panel.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

import 'support/fake_host_client.dart';

class _TerminalHost extends FakeHostClient {
  final typed = <String>[];
  final kept = <String>[];

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async {
    if (method == HostMethods.terminalInput) {
      typed.add(payload['data']! as String);
    }
    if (method == HostMethods.terminalClear) {
      kept.add(payload['keep']! as String);
    }
    return super.request(method, payload);
  }
}

(WorkspaceStore, _TerminalHost) _open({
  String folder = '/tmp/demo',
  int? exitCode,
}) {
  final host = _TerminalHost();
  final store = WorkspaceStore(host);
  final now = DateTime.utc(2026);
  store.projects.value = [
    Project(
      id: 'p1',
      name: 'Demo',
      rootPath: folder,
      createdAt: now,
      updatedAt: now,
    ),
  ];
  store.selectedProjectId.value = 'p1';
  store.isConnected.value = true;
  store.terminals.sessions.value = [
    TerminalInfo(
      id: 't1',
      projectId: 'p1',
      workingDirectory: folder,
      exitCode: exitCode,
    ),
  ];
  store.terminals.selectedId.value = 't1';
  return (store, host);
}

void main() {
  Future<void> pump(WidgetTester tester, WorkspaceStore store) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TerminalPanel(store: store)),
      ),
    );
    await tester.pump();
  }

  final button = find.widgetWithIcon(
    IconButton,
    Icons.cleaning_services_outlined,
  );

  testWidgets('Clear empties the screen without typing anything', (
    tester,
  ) async {
    final (store, host) = _open();
    final screen = store.terminals.screenFor('t1');
    await pump(tester, store);
    for (var i = 0; i < 300; i++) {
      screen.write('line-$i\r\n');
    }
    screen.write(r'demo$ half');
    await tester.pump();
    final focused = FocusManager.instance.primaryFocus;

    await tester.tap(button);
    await tester.pump();

    expect(screen.buffer.getText().trim(), r'demo$ half');
    expect(screen.buffer.height, screen.viewHeight);
    expect(screen.buffer.cursorY, 0);
    expect(host.typed, isEmpty);
    expect(FocusManager.instance.primaryFocus, same(focused));

    // Typing goes on where it was, on the screen and after a reconnect.
    screen.write('-done\r\nnext');
    expect(screen.buffer.getText().trim(), 'demo\$ half-done\nnext');
    final redrawn = Terminal()..write('${host.kept.single}-done');
    expect(redrawn.buffer.getText().trim(), r'demo$ half-done');
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Clear works on a shell that has exited', (tester) async {
    final (store, _) = _open(exitCode: 0);
    final screen = store.terminals.screenFor('t1')..write('old\r\n');
    await pump(tester, store);
    await tester.tap(button);
    await tester.pump();
    expect(screen.buffer.getText().trim(), isEmpty);
  });

  test('a line wrapped over several rows is kept whole', () {
    final (store, _) = _open();
    final screen = store.terminals.screenFor('t1')..resize(20, 5);
    screen.write('old\r\nold\r\n${'x' * 50}');
    store.terminals.clear('t1');
    expect('x'.allMatches(screen.buffer.getText()), hasLength(50));
    expect(screen.buffer.getText(), isNot(contains('old')));
    expect(screen.buffer.cursorY, 2);
  });

  testWidgets('a full-screen program gets no stray keys', (tester) async {
    final (store, host) = _open();
    store.terminals.screenFor('t1').write('\x1b[?1049h');
    await pump(tester, store);

    await tester.tap(button);
    await tester.pump();

    expect(host.typed, isEmpty);
    expect(find.textContaining('Quit the full-screen program'), findsOneWidget);
  });

  test(
    'in a real shell, output goes while a command is still running',
    () async {
      final (store, host) = _open();
      final screen = store.terminals.screenFor('t1');
      final dir = await Directory.systemTemp.createTemp('cf-clear-');
      addTearDown(() => dir.delete(recursive: true));
      final shell = await Process.start(
        '/usr/bin/script',
        ['-q', '/dev/null', '/bin/zsh', '-f', '-i'],
        workingDirectory: dir.path,
        environment: {'TERM': 'xterm-256color'},
      );
      addTearDown(() => shell.kill(ProcessSignal.sigkill));
      shell.stdout.transform(utf8.decoder).listen(screen.write);

      Future<void> until(bool Function(String) done) async {
        for (var i = 0; i < 100; i++) {
          if (done(screen.buffer.getText())) return;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        fail('Still showing:\n${screen.buffer.getText()}');
      }

      shell.stdin.write('for i in {1..200}; do echo line-\$i; done\r');
      await until((t) => t.contains('line-200'));
      expect(screen.buffer.height, greaterThan(screen.viewHeight));
      shell.stdin.write('sleep 1; echo slept\r');
      await until((t) => t.contains('sleep 1; echo slept\n'));

      store.terminals.clear('t1');
      expect(screen.buffer.getText().trim(), isEmpty);
      expect(screen.buffer.height, screen.viewHeight);

      await until((t) => t.contains('slept'));
      shell.stdin.write('echo still-\$((40+2))\r');
      await until((t) => t.contains('still-42'));
      expect(screen.buffer.getText(), isNot(contains('line-')));
      expect(host.typed, isEmpty);
    },
    skip: Platform.isMacOS ? false : 'Uses the macOS script and zsh',
  );
}
