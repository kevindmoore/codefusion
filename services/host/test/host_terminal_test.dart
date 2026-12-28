@TestOn('mac-os || linux')
library;

import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/host_service.dart';
import 'package:codefusion_host/src/terminals/terminal_manager.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';

void main() {
  late CodeFusionDatabase db;
  late CodeFusionHostService host;
  late HostClient client;
  late Directory projectDir;
  late Directory logDir;
  late StringBuffer output;
  late List<HostEnvelope> exits;
  late StreamSubscription<HostEnvelope> sub;

  setUp(() async {
    projectDir = await Directory.systemTemp.createTemp('cf_term_project_');
    logDir = await Directory.systemTemp.createTemp('cf_term_log_');
    db = CodeFusionDatabase(NativeDatabase.memory());
    // A plain shell, so the user's own startup files can't change the output.
    host = CodeFusionHostService(
      db: db,
      hostLogPath: '${logDir.path}/host.log',
      terminalManager: TerminalManager(shell: '/bin/sh', shellArgs: const []),
    );
    await host.start();
    client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
    await client.connect();
    output = StringBuffer();
    exits = [];
    sub = client.events.listen((e) {
      if (e.method == HostMethods.eventTerminalOutput) {
        output.write(e.payload['data']);
      } else if (e.method == HostMethods.eventTerminalExit) {
        exits.add(e);
      }
    });
  });

  tearDown(() async {
    await sub.cancel();
    await client.dispose();
    await host.stop();
    await db.close();
    await projectDir.delete(recursive: true);
    await logDir.delete(recursive: true);
  });

  Future<void> until(bool Function() test, String what) async {
    final end = DateTime.now().add(const Duration(seconds: 10));
    while (!test()) {
      if (DateTime.now().isAfter(end)) fail('timed out waiting for $what');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  test(
    'a shell runs in the project folder, resizes, and stops on Ctrl-C',
    () async {
      final project = await client.addProject(projectDir.path, name: 'Demo');
      final term = await client.openTerminal(project.id, cols: 90, rows: 20);
      expect(term.workingDirectory, projectDir.path);

      // `pwd -P` resolves /var -> /private/var on macOS.
      final real = projectDir.resolveSymbolicLinksSync();
      await client.terminalInput(term.id, 'pwd -P; stty size\n');
      await until(() => output.toString().contains('20 90'), 'start size');
      expect(output.toString(), contains(real));

      await client.resizeTerminal(term.id, 132, 40);
      await client.terminalInput(term.id, 'stty size\n');
      await until(() => output.toString().contains('40 132'), 'new size');

      // Ctrl-C interrupts the running command, not the shell.
      // The shell reads the next line only once `sleep` ends, so seeing 42
      // well inside its 30 seconds means Ctrl-C stopped it.
      final started = DateTime.now();
      await client.terminalInput(term.id, 'sleep 30\n');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await client.terminalInput(term.id, '\x03');
      // The typed line echoes as `after-$((40+2))`; only running it prints 42.
      await client.terminalInput(
        term.id,
        r'echo after-$((40+2))'
        '\n',
      );
      await until(() => output.toString().contains('after-42'), 'Ctrl-C');
      expect(output.toString(), contains('^C'));
      expect(DateTime.now().difference(started).inSeconds, lessThan(10));

      // A reconnecting app gets the kept output to redraw.
      final listed = await client.listTerminals();
      expect(listed.single.$1.id, term.id);
      expect(listed.single.$2, contains('after-42'));

      await client.terminalInput(term.id, 'exit 3\n');
      await until(() => exits.isNotEmpty, 'exit');
      expect(exits.single.payload['terminalId'], term.id);
      expect((await client.listTerminals()).single.$1.isRunning, isFalse);

      await client.closeTerminal(term.id);
      expect(await client.listTerminals(), isEmpty);
    },
  );

  test('clearing forgets old output while a command keeps running', () async {
    final project = await client.addProject(projectDir.path, name: 'Demo');
    final term = await client.openTerminal(project.id);
    await client.terminalInput(term.id, 'echo old-\$((1+1)); cat\r');
    await until(() => output.toString().contains('old-2'), 'the output');

    await client.clearTerminal(term.id, keep: r'kept$ ');
    expect((await client.listTerminals()).single.$2, r'kept$ ');

    // `cat` is still running and was sent nothing.
    await client.terminalInput(term.id, 'after\r');
    await until(() => output.toString().contains('after'), 'cat');
    final (info, kept) = (await client.listTerminals()).single;
    expect(info.isRunning, isTrue);
    expect(kept, startsWith(r'kept$ '));
    expect(kept, isNot(contains('old-2')));
  });

  test('closing a running shell ends it and its command', () async {
    final project = await client.addProject(projectDir.path, name: 'Demo');
    final term = await client.openTerminal(project.id);
    await client.terminalInput(term.id, 'sleep 60\n');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await client.closeTerminal(term.id);
    await until(() => exits.isNotEmpty, 'exit after close');
    expect(await client.listTerminals(), isEmpty);
  });

  test('an unknown project is refused', () async {
    await expectLater(client.openTerminal('nope'), throwsA(anything));
  });
}
