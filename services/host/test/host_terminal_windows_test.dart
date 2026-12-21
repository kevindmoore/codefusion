@TestOn('windows')
library;

import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/host_service.dart';
import 'package:codefusion_host/src/terminals/conpty_process.dart';
import 'package:codefusion_host/src/terminals/terminal_manager.dart';
import 'package:core/core.dart';
import 'package:core/io.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';

/// The Terminal panel on Windows: PowerShell in a pseudo console (ConPTY).
void main() {
  late CodeFusionDatabase db;
  late CodeFusionHostService host;
  late HostClient client;
  late Directory projectDir;
  late Directory logDir;
  late StringBuffer output;
  late List<HostEnvelope> exits;
  late StreamSubscription<HostEnvelope> sub;

  // Screen output with the console's escape codes (colours, cursor moves,
  // titles) taken out.
  final escapes = RegExp(r'\x1B\[[0-9;?]*[ -/]*[@-~]|\x1B\][^\x07]*\x07');
  String screen() => output.toString().replaceAll(escapes, '');

  setUp(() async {
    projectDir = await Directory.systemTemp.createTemp('cf_term_project_');
    logDir = await Directory.systemTemp.createTemp('cf_term_log_');
    db = CodeFusionDatabase(NativeDatabase.memory());
    host = CodeFusionHostService(
      db: db,
      hostLogPath: '${logDir.path}/host.log',
      // Windows PowerShell without the user's profile, so their startup
      // script can't change the output.
      terminalManager: TerminalManager(
        shell: 'powershell.exe',
        shellArgs: const ['-NoLogo', '-NoProfile'],
      ),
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
    final end = DateTime.now().add(const Duration(seconds: 20));
    while (!test()) {
      if (DateTime.now().isAfter(end)) {
        fail('timed out waiting for $what; screen:\n${screen()}');
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  test('PowerShell runs in the project folder, resizes, stops on Ctrl-C, '
      'and exits', () async {
    final project = await client.addProject(projectDir.path, name: 'Demo');
    final term = await client.openTerminal(project.id, cols: 90, rows: 20);

    // Enter is a carriage return, as a terminal sends it. Each check prints
    // a value only running the line produces (not its echo).
    await client.terminalInput(
      term.id,
      r'"at=" + (Get-Location).Path; "w=" + $Host.UI.RawUI.WindowSize.Width'
      '\r',
    );
    await until(() => screen().contains('w=90'), 'start size');
    // Compared by folder name: the temp path may come as a short 8.3 name
    // (C:\Users\RUNNER~1\…) while PowerShell prints the long one.
    final folder = projectDir.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
    expect(
      screen(),
      matches(
        RegExp('at=.*\\\\${RegExp.escape(folder)}\\r?\$', multiLine: true),
      ),
    );

    await client.resizeTerminal(term.id, 132, 40);
    await client.terminalInput(
      term.id,
      r'"w=" + $Host.UI.RawUI.WindowSize.Width'
      '\r',
    );
    await until(() => screen().contains('w=132'), 'new size');

    final started = DateTime.now();
    await client.terminalInput(term.id, 'Start-Sleep 30\r');
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await client.terminalInput(term.id, '\x03');
    // Windows drops keys typed before Ctrl-C is handled, so wait for the
    // prompt to come back first.
    await until(() {
      final s = screen();
      return s.substring(s.lastIndexOf('Start-Sleep 30')).contains('PS ');
    }, 'prompt after Ctrl-C');
    await client.terminalInput(term.id, '"after-" + (40+2)\r');
    await until(() => screen().contains('after-42'), 'Ctrl-C');
    expect(DateTime.now().difference(started).inSeconds, lessThan(15));

    final listed = await client.listTerminals();
    expect(listed.single.$2, contains('after-42'));

    await client.terminalInput(term.id, 'exit 3\r');
    await until(() => exits.isNotEmpty, 'exit');
    expect(exits.single.payload['exitCode'], 3);
    expect((await client.listTerminals()).single.$1.isRunning, isFalse);
    await client.closeTerminal(term.id);
  });

  test('closing a running shell ends it and its command', () async {
    final project = await client.addProject(projectDir.path, name: 'Demo');
    final term = await client.openTerminal(project.id);
    await client.terminalInput(
      term.id,
      r'"pid=" + $PID'
      '\r',
    );
    await until(() => RegExp(r'pid=\d+').hasMatch(screen()), 'pid');
    final pid = RegExp(r'pid=(\d+)').firstMatch(screen())!.group(1)!;
    await client.terminalInput(term.id, 'ping -n 60 127.0.0.1\r');
    await Future<void>.delayed(const Duration(milliseconds: 500));

    await client.closeTerminal(term.id);
    await until(() => exits.isNotEmpty, 'exit after close');
    expect(await client.listTerminals(), isEmpty);
    final alive = Process.runSync('tasklist', ['/FI', 'PID eq $pid']);
    expect(alive.stdout as String, isNot(contains(pid)));
  });

  test('quotes arguments the way Windows programs split them', () {
    expect(ConPtyProcess.quote('plain'), 'plain');
    expect(ConPtyProcess.quote('two words'), '"two words"');
    expect(ConPtyProcess.quote(''), '""');
    expect(ConPtyProcess.quote(r'say "hi"'), r'"say \"hi\""');
    expect(
      ConPtyProcess.quote(r'C:\dir with space\'),
      r'"C:\dir with space\\"',
    );
  });

  test("a shell's PATH adds the AI tools' install folders that exist", () {
    final home = Directory.systemTemp.createTempSync('cf_shell_path_');
    addTearDown(() => home.deleteSync(recursive: true));
    final localBin = Directory('${home.path}\\.local\\bin')
      ..createSync(recursive: true);
    final platform = PlatformEnv(
      environment: {
        'USERPROFILE': home.path,
        'LOCALAPPDATA': '${home.path}\\Local',
        'PATH': r'C:\Windows\System32;C:\Tools',
      },
      isWindows: true,
    );
    expect(
      TerminalManager.shellPath(platform),
      'C:\\Windows\\System32;C:\\Tools;${localBin.path}',
    );

    // Already on PATH (in any case): not added twice.
    final again = PlatformEnv(
      environment: {
        'USERPROFILE': home.path,
        'PATH': 'C:\\Tools;${localBin.path.toUpperCase()}',
      },
      isWindows: true,
    );
    expect(
      TerminalManager.shellPath(again),
      'C:\\Tools;${localBin.path.toUpperCase()}',
    );
  });

  test('`claude` from ~/.local/bin runs in a terminal', () async {
    // Uses this computer's folders: only when Claude Code is installed
    // there and PATH lacks it (as its Windows installer leaves things).
    final platform = PlatformEnv.current;
    final claude = platform.findIn('claude', [
      platform.inHome(['.local', 'bin']),
    ]);
    if (claude == null || platform.findExecutable('claude') != null) {
      markTestSkipped('needs claude only in ~/.local/bin');
      return;
    }
    final project = await client.addProject(projectDir.path, name: 'Demo');
    final term = await client.openTerminal(project.id);
    await client.terminalInput(
      term.id,
      r'"found=" + (Get-Command claude).Source'
      '\r',
    );
    await until(() => screen().contains('found=$claude'), 'claude on PATH');
    await client.closeTerminal(term.id);
  });
}
