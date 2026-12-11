import 'dart:io';

import 'package:codefusion/services/host_launch_state.dart';
import 'package:codefusion/services/host_launcher.dart';
import 'package:codefusion/services/host_service_channel.dart';
import 'package:codefusion/services/login_shell_path.dart';
import 'package:core/io.dart';
import 'package:flutter_test/flutter_test.dart';

const _hostExe = '/Apps/CodeFusion.app/Contents/Helpers/bin/codefusion_host';

/// One simulated process.
class _Proc {
  _Proc(this.command, {this.listens = false, this.readyAt});

  final String command;
  final bool listens;
  final DateTime? readyAt;
  DateTime? exitAt;
  bool ignoresTerm = false;
}

/// Processes, the port and a clock that only moves when the launcher
/// sleeps.
class _Sim {
  DateTime now = DateTime(2026);
  final procs = <int, _Proc>{};
  final terminated = <int>[];
  final killed = <int>[];
  final started = <({int pid, DateTime at})>[];

  /// How long a Host takes to exit after SIGTERM (it closes each client
  /// before the port).
  Duration termDelay = const Duration(seconds: 7);
  int nextPid = 1000;
  bool lsofWorks = true;
  bool? portOverride;
  bool? healthOverride;

  /// The next Host exits at once whatever the port check says.
  bool newHostExits = false;

  void _tick() =>
      procs.removeWhere((_, p) => p.exitAt != null && !now.isBefore(p.exitAt!));

  Future<void> sleep(Duration d) async {
    now = now.add(d);
    _tick();
  }

  bool get portBusy => portOverride ?? procs.values.any((p) => p.listens);

  Future<bool> health(Uri _) async {
    _tick();
    return healthOverride ??
        procs.values.any(
          (p) => p.listens && (p.readyAt == null || !now.isBefore(p.readyAt!)),
        );
  }

  Future<String?> command(int pid) async {
    _tick();
    return procs[pid]?.command;
  }

  Future<List<int>> listening(int _) async => [
    if (lsofWorks)
      for (final MapEntry(:key, :value) in procs.entries)
        if (value.listens) key,
  ];

  void terminate(int pid) {
    terminated.add(pid);
    final p = procs[pid];
    if (p != null && !p.ignoresTerm) p.exitAt ??= now.add(termDelay);
  }

  void forceKill(int pid) {
    killed.add(pid);
    procs.remove(pid);
  }

  /// A new Host: exits at once (exit 2) when the port is taken.
  Future<int> start(
    String exe,
    List<String> args,
    Map<String, String> env,
    String dir,
  ) async {
    final pid = nextPid++;
    started.add((pid: pid, at: now));
    if (portBusy || newHostExits) {
      procs[pid] = _Proc('/bin/sh')
        ..exitAt = now.add(const Duration(milliseconds: 300));
    } else {
      procs[pid] = _Proc(
        _hostExe,
        listens: true,
        readyAt: now.add(const Duration(milliseconds: 500)),
      );
    }
    return pid;
  }
}

class _FakeNative extends HostServiceChannel {
  final stopOnQuit = <int?>[];

  @override
  Future<void> setStopOnQuitPid(int? pid) async => stopOnQuit.add(pid);
}

void main() {
  late Directory home;
  late _Sim sim;
  late _FakeNative native;

  setUp(() {
    home = Directory.systemTemp.createTempSync('cf_launcher');
    sim = _Sim();
    native = _FakeNative();
  });
  tearDown(() => home.deleteSync(recursive: true));

  HostLauncher launcher() => HostLauncher(
    hostUri: Uri.parse('ws://127.0.0.1:7499'),
    bundledHostPath: _hostExe,
    loginShellPath: LoginShellPath(
      environment: const {'SHELL': '/bin/zsh', 'HOME': ''},
      runner: (_, _, _) async => (exitCode: 0, stdout: ''),
    ),
    healthCheck: sim.health,
    startProcess: sim.start,
    listeningPids: sim.listening,
    terminate: sim.terminate,
    forceKill: sim.forceKill,
    processCommand: sim.command,
    portInUse: (_, _) async => sim.portBusy,
    clock: () => sim.now,
    sleep: sim.sleep,
    native: native,
    environment: {'HOME': home.path},
    platform: PosixCommands(
      env: PlatformEnv(environment: {'HOME': home.path}, isWindows: false),
      isMacOS: true,
    ),
  );

  group('stop', () {
    test('stops the Host on the port and starts nothing', () async {
      sim.procs[100] = _Proc(_hostExe, listens: true);
      final l = launcher();

      expect(await l.stop(), isTrue);

      expect(sim.terminated, [100]);
      expect(sim.procs, isEmpty);
      expect(sim.started, isEmpty);
      expect(l.startedPid, isNull);
      expect(l.state.value, HostLaunchState.stopped);
    });

    test('kills a Host that ignores SIGTERM', () async {
      sim.procs[100] = _Proc(_hostExe, listens: true)..ignoresTerm = true;
      final l = launcher();
      expect(await l.stop(), isTrue);
      expect(sim.killed, [100]);
    });

    test('reports failure when the port never frees', () async {
      sim.portOverride = true;
      final l = launcher();
      expect(await l.stop(), isFalse);
      expect(l.lastError.value, contains('still in use'));
    });
  });

  group('restart', () {
    test('waits for the old Host to exit and free the port before '
        'starting', () async {
      sim.procs[100] = _Proc(_hostExe, listens: true);
      final l = launcher();
      final t0 = sim.now;

      expect(await l.restart(), isTrue);

      expect(sim.terminated, [100]);
      expect(sim.killed, isEmpty);
      final start = sim.started.single;
      expect(start.at.difference(t0), greaterThanOrEqualTo(sim.termDelay));
      expect(l.startedPid, start.pid);
      expect(await sim.command(start.pid), _hostExe);
      expect(l.state.value, HostLaunchState.running);
    });

    test('SIGKILLs an old Host that ignores SIGTERM, then starts', () async {
      sim.procs[100] = _Proc(_hostExe, listens: true)..ignoresTerm = true;
      final l = launcher();
      final t0 = sim.now;

      expect(await l.restart(), isTrue);

      expect(sim.killed, [100]);
      expect(
        sim.started.single.at.difference(t0),
        greaterThanOrEqualTo(l.stopTimeout),
      );
    });

    test('fails when the port never frees', () async {
      sim.portOverride = true;
      final l = launcher();
      expect(await l.restart(), isFalse);
      expect(sim.started, isEmpty);
      expect(l.state.value, HostLaunchState.failed);
      expect(l.lastError.value, contains('still in use'));
    });

    test(
      'a Host that answers while the new one exited is not success',
      () async {
        // Another Host we can't see (lsof finds nothing, the port check
        // misses it) still answers /health; ours exits at once.
        sim
          ..lsofWorks = false
          ..portOverride = false
          ..healthOverride = true
          ..newHostExits = true;
        final l = launcher();

        final ok = await l.restart();

        expect(ok, isFalse);
        expect(l.state.value, HostLaunchState.failed);
        expect(l.lastError.value, contains('Another Host answers'));
        expect(l.startedPid, isNull);
      },
    );

    test(
      'does not signal a remembered pid that is now another program',
      () async {
        final l = launcher();
        l.startedPid = 555;
        sim.procs[555] = _Proc('/usr/bin/vim');

        await l.restart();

        expect(sim.terminated, isNot(contains(555)));
        expect(sim.procs, contains(555));
      },
    );
  });

  group('start', () {
    test('a Host that exits right after starting is forgotten', () async {
      // Something else holds the port but doesn't answer /health.
      sim.portOverride = true;
      final l = launcher()..keepRunning.value = false;

      expect(await l.ensureRunning(), isFalse);

      final pid = sim.started.single.pid;
      expect(native.stopOnQuit, [pid, null]);
      expect(l.startedPid, isNull);
      expect(l.lastError.value, contains('exited'));
    });

    test('refreshStatus forgets a started Host that has exited', () async {
      final l = launcher()..keepRunning.value = false;
      expect(await l.ensureRunning(), isTrue);
      final pid = l.startedPid!;
      sim.procs.remove(pid);

      await l.refreshStatus();

      expect(l.startedPid, isNull);
      expect(native.stopOnQuit.last, isNull);
      expect(l.state.value, HostLaunchState.stopped);
    });

    test('macOS starts the Host through sh, logging to the data folder, '
        'with the login PATH', () async {
      final starts = <(String, List<String>, Map<String, String>)>[];
      final l = HostLauncher(
        hostUri: Uri.parse('ws://127.0.0.1:7499'),
        bundledHostPath: _hostExe,
        loginShellPath: LoginShellPath(
          environment: const {'SHELL': '/bin/zsh', 'HOME': ''},
          runner: (_, _, _) async => (exitCode: 0, stdout: ''),
        ),
        healthCheck: sim.health,
        startProcess: (exe, args, env, dir) {
          starts.add((exe, args, env));
          return sim.start(exe, args, env, dir);
        },
        listeningPids: sim.listening,
        processCommand: sim.command,
        portInUse: (_, _) async => sim.portBusy,
        clock: () => sim.now,
        sleep: sim.sleep,
        native: native,
        platform: PosixCommands(
          env: PlatformEnv(environment: {'HOME': home.path}, isWindows: false),
          isMacOS: true,
        ),
        environment: {'HOME': home.path},
      );
      expect(await l.ensureRunning(), isTrue);
      final (exe, args, env) = starts.single;
      expect(exe, '/bin/sh');
      expect(args, containsAllInOrder(['${home.path}/.codefusion/host.log']));
      expect(args.last, _hostExe);
      expect(env, contains('PATH'));
    });

    test('Windows starts the .exe itself with the inherited PATH, and '
        'recognizes it in tasklist', () async {
      final starts = <(String, List<String>, Map<String, String>)>[];
      final windowsEnv = {'USERPROFILE': home.path};
      const exe = r'C:\Apps\CodeFusion\CodeFusionHost\bin\codefusion_host.exe';
      final l = HostLauncher(
        hostUri: Uri.parse('ws://127.0.0.1:7499'),
        bundledHostPath: exe,
        healthCheck: sim.health,
        startProcess: (e, args, env, dir) async {
          starts.add((e, args, env));
          final pid = await sim.start(e, args, env, dir);
          // tasklist names the image, not the path.
          final p = sim.procs[pid]!;
          sim.procs[pid] = _Proc(
            'CODEFUSION_HOST.EXE',
            listens: p.listens,
            readyAt: p.readyAt,
          );
          return pid;
        },
        listeningPids: sim.listening,
        terminate: sim.terminate,
        forceKill: sim.forceKill,
        processCommand: sim.command,
        portInUse: (_, _) async => sim.portBusy,
        clock: () => sim.now,
        sleep: sim.sleep,
        native: native,
        platform: WindowsCommands(
          env: PlatformEnv(environment: windowsEnv, isWindows: true),
        ),
        environment: windowsEnv,
      );
      expect(await l.ensureRunning(), isTrue);
      final (started, args, env) = starts.single;
      expect(started, exe);
      expect(args, isEmpty);
      expect(env.containsKey('PATH'), isFalse);
      expect(env['CODEFUSION_HOST_PORT'], '7499');

      // The started pid still counts as ours, so a stop includes it.
      final pid = l.startedPid!;
      expect(await l.stop(), isTrue);
      expect(sim.terminated, contains(pid));
    });
  });
}
