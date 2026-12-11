import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/runners/flutter_machine_session.dart';
import 'package:core/core.dart';
import 'package:core/io.dart';
import 'package:path/path.dart' as p;

/// What a runner action did, with a line for the log when there is one.
typedef RunnerActionResult = ({bool ok, String? message});

class ManagedProcessHandle {
  ManagedProcessHandle({
    required this.config,
    required this._process,
    required this._onLog,
    required this._onStatus,
    this.pidFilePath,
    bool flutterMachine = false,
  }) : startedAt = DateTime.now().toUtc() {
    if (flutterMachine) flutter = FlutterMachineSession(_writeRaw);
    _attach();
  }

  final RunnerConfig config;
  final Process _process;
  final void Function(ProcessLogEvent) _onLog;
  final void Function(ProcessStatus) _onStatus;
  final String? pidFilePath;
  final DateTime startedAt;
  DateTime? endedAt;
  int? exitCode;
  ProcessStatus status = ProcessStatus.running;
  final _done = Completer<int>();

  /// Set for `flutter run --machine`; drives reloads through the tool.
  FlutterMachineSession? flutter;

  Future<int> get done => _done.future;
  int get pid => _process.pid;

  void writeStdin(String input) {
    // A machine-mode Flutter tool reads only JSON-RPC from stdin.
    if (flutter == null) _writeRaw(input);
  }

  void _writeRaw(String input) {
    if (status == ProcessStatus.running) {
      _process.stdin.writeln(input);
      unawaited(_process.stdin.flush().catchError((_) {}));
    }
  }

  /// Adds a line of CodeFusion's own to this runner's log.
  void log(String text, {bool isError = false}) => _onLog(
    ProcessLogEvent(
      processId: config.id,
      isError: isError,
      line: text,
      timestamp: DateTime.now().toUtc(),
    ),
  );

  /// Hot reload or hot restart. Uses the Flutter tool's JSON-RPC when the
  /// app runs in machine mode, so the result is known; otherwise signals.
  Future<RunnerActionResult> reload({required bool full}) async {
    final session = flutter;
    if (session != null && session.isStarted) {
      final result = await session.restart(full: full);
      log(result.message, isError: !result.ok);
      return (ok: result.ok, message: result.message);
    }
    final ok = sendFlutterSignal(
      full ? ProcessSignal.sigusr2 : ProcessSignal.sigusr1,
      full ? 'R' : 'r',
    );
    return (ok: ok, message: null);
  }

  /// Sends [signal] to the Flutter tool PID (from [pidFilePath] when available)
  /// because non-TTY `flutter run` processes ignore piped stdin shortcuts.
  bool sendFlutterSignal(ProcessSignal signal, String stdinFallback) {
    if (status != ProcessStatus.running) return false;
    // Windows has no SIGUSR1/2 (sending one throws): only the keystroke.
    if (Platform.isWindows) {
      writeStdin(stdinFallback);
      return true;
    }
    var signaled = false;
    if (pidFilePath != null) {
      try {
        final raw = File(pidFilePath!).readAsStringSync().trim();
        final targetPid = int.tryParse(raw);
        if (targetPid != null && targetPid > 0) {
          signaled = Process.killPid(targetPid, signal);
        }
      } catch (_) {}
    }
    if (!signaled) {
      signaled = _process.kill(signal);
    }
    writeStdin(stdinFallback);
    return signaled;
  }

  void _attach() {
    final outDone = Completer<void>();
    final errDone = Completer<void>();
    _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          final session = flutter;
          if (session == null) {
            log(line);
            return;
          }
          for (final l in session.handleLine(line)) {
            log(l.text, isError: l.isError);
          }
        }, onDone: outDone.complete);
    _process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) => log(line, isError: true), onDone: errDone.complete);

    Timer? timer;
    if (config.timeoutSeconds != null) {
      timer = Timer(Duration(seconds: config.timeoutSeconds!), () {
        if (status == ProcessStatus.running) {
          status = ProcessStatus.timedOut;
          _onStatus(status);
          ProcessStopper.stop(_process);
        }
      });
    }

    _process.exitCode.then((code) async {
      timer?.cancel();
      // The exit can be seen before the last output lines are read; wait
      // for both pipes so "completed" comes after all of the output. A
      // child that keeps a pipe open must not hold the status up for long.
      await Future.wait([outDone.future, errDone.future])
          .timeout(const Duration(seconds: 2), onTimeout: () => const []);
      flutter?.close();
      if (pidFilePath != null) {
        try {
          final f = File(pidFilePath!);
          if (f.existsSync()) f.deleteSync();
        } catch (_) {}
      }
      endedAt = DateTime.now().toUtc();
      exitCode = code;
      if (status == ProcessStatus.running) {
        status = _stopping
            ? ProcessStatus.cancelled
            : (code == 0 ? ProcessStatus.completed : ProcessStatus.failed);
        _onStatus(status);
      }
      if (!_done.isCompleted) _done.complete(code);
    });
  }

  bool _stopping = false;

  /// How long a runner may take to exit after being asked to stop, before
  /// it is killed. Docker Compose stops each container in turn (up to 10 s
  /// each by default), and killing it early leaves them running; JVM
  /// servers also shut down slowly.
  static Duration stopGrace(String moduleId) => switch (moduleId) {
    RunnerPresets.dockerCompose => const Duration(seconds: 30),
    RunnerPresets.jvm => const Duration(seconds: 10),
    _ => const Duration(seconds: 3),
  };

  Future<void> stop() async {
    if (status != ProcessStatus.running || _stopping) return;
    _stopping = true;
    // Ask Flutter to stop the app first: killing the tool can leave the app
    // running on a phone or emulator.
    final session = flutter;
    if (session != null && session.isStarted && await session.stopApp()) {
      await _done.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () => -1,
      );
    }
    if (status != ProcessStatus.running) return;
    status = ProcessStatus.cancelled;
    _onStatus(status);
    ProcessStopper.stop(_process);
    await _done.future.timeout(
      stopGrace(config.moduleId),
      onTimeout: () {
        ProcessStopper.stop(_process, force: true);
        return -1;
      },
    );
  }
}

class ProcessEngine {
  final Map<String, ManagedProcessHandle> _active = {};
  final _logs = StreamController<ProcessLogEvent>.broadcast();
  final _statuses = StreamController<(String, ProcessStatus)>.broadcast();

  Stream<ProcessLogEvent> get logs => _logs.stream;
  Stream<(String, ProcessStatus)> get statusChanges => _statuses.stream;

  Future<ManagedProcessHandle> start(RunnerConfig config) async {
    final existing = _active[config.id];
    if (existing != null && existing.status == ProcessStatus.running) {
      await existing.stop();
    }
    final args = [...config.arguments];
    String? pidFilePath;
    if (_isFlutterRun(config.executable, args) &&
        !args.contains('--pid-file')) {
      final safeId = config.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      pidFilePath = p.join(
        Directory.systemTemp.path,
        'codefusion_flutter_$safeId.pid',
      );
      args.addAll(['--pid-file', pidFilePath]);
    }
    final Process process;
    try {
      // Finds `flutter.bat`, `npm.cmd` and `gradlew.bat` on Windows, and
      // keeps `cmd.exe` from reading their arguments as shell syntax.
      final command = ProcessCommand.resolve(config.executable, args);
      process = await Process.start(
        command.executable,
        command.arguments,
        workingDirectory: config.workingDirectory,
        environment: command.environmentFor(
          config.environment.isEmpty ? null : config.environment,
        ),
        runInShell: false,
      );
    } on ProcessException catch (e) {
      // Say why in the runner's own log, not only in the Host log.
      _logs.add(
        ProcessLogEvent(
          processId: config.id,
          isError: true,
          line: 'Could not start ${config.executable}: ${e.message}',
          timestamp: DateTime.now().toUtc(),
        ),
      );
      _statuses.add((config.id, ProcessStatus.failed));
      rethrow;
    }
    // Writing to an app that already exited fails with "broken pipe" on
    // stdin's done future; unheard, that error escapes and can crash the
    // Host.
    unawaited(process.stdin.done.catchError((Object _) {}));
    final handle = ManagedProcessHandle(
      config: config,
      process: process,
      pidFilePath: pidFilePath,
      flutterMachine:
          _isFlutterRun(config.executable, args) && args.contains('--machine'),
      onLog: _logs.add,
      onStatus: (s) => _statuses.add((config.id, s)),
    );
    _active[config.id] = handle;
    _statuses.add((config.id, ProcessStatus.running));
    return handle;
  }

  static bool _isFlutterRun(String executable, List<String> args) {
    // `flutter`, `/opt/flutter/bin/flutter` or `C:\flutter\bin\flutter.bat`.
    final base = p.basenameWithoutExtension(FileNames.of(executable));
    return base.toLowerCase() == 'flutter' && args.contains('run');
  }

  /// Actions that run as their own process instead of acting on the app.
  static const tasks = {'analyze', 'test'};

  /// Runs `flutter analyze` or `flutter test` for a Flutter runner.
  Future<RunnerActionResult> runTask(RunnerConfig runner, String task) async {
    if (!tasks.contains(task) || runner.moduleId != 'flutter') {
      return (ok: false, message: '$task is not available for this runner.');
    }
    final handle = await start(
      runner.copyWith(
        // Its own id keeps its output and status apart from the app's.
        id: ProcessTask.id(runner.id, task),
        name: '${runner.name} · $task',
        arguments: [task],
        timeoutSeconds: 30 * 60,
      ),
    );
    handle.log('Running flutter $task in ${runner.workingDirectory ?? '.'}');
    unawaited(
      handle.done.then((code) {
        if (handle.status == ProcessStatus.cancelled) return;
        handle.log(
          code == 0
              ? 'flutter $task finished with no problems.'
              : 'flutter $task finished with exit code $code.',
          isError: code != 0,
        );
      }),
    );
    return (ok: true, message: null);
  }

  /// The config a running (or finished) runner was started with.
  RunnerConfig? configOf(String runnerId) => _active[runnerId]?.config;

  /// Status of every runner and task the Host has started since it began.
  Map<String, ProcessStatus> get statuses => {
    for (final e in _active.entries) e.key: e.value.status,
  };

  /// Stops [runnerId] and its tasks and forgets them.
  Future<void> remove(String runnerId) async {
    final ids = [
      for (final id in _active.keys)
        if (id == runnerId || id.startsWith('$runnerId:')) id,
    ];
    for (final id in ids) {
      await _active.remove(id)?.stop();
    }
  }

  Future<void> stop(String runnerId) async {
    await _active[runnerId]?.stop();
  }

  void writeStdin(String runnerId, String input) {
    _active[runnerId]?.writeStdin(input);
  }

  Future<ManagedProcessHandle?> restart(String runnerId) async {
    final existing = _active[runnerId];
    if (existing == null) return null;
    await existing.stop();
    return start(existing.config);
  }

  /// Acts on a running runner. `analyze` and `test` go through [runTask].
  Future<RunnerActionResult> executeAction(
    String runnerId,
    String action,
  ) async {
    const notRunning = (ok: false, message: 'The runner is not running.');
    final handle = _active[runnerId];
    switch (action) {
      case 'hotReload':
      case 'hotRestart':
        if (handle == null || handle.status != ProcessStatus.running) {
          return notRunning;
        }
        return handle.reload(full: action == 'hotRestart');
      case 'restart':
        return (await restart(runnerId)) == null
            ? notRunning
            : (ok: true, message: null);
      case 'stop':
        await stop(runnerId);
        return (ok: true, message: null);
      default:
        throw ArgumentError.value(action, 'action', 'Unknown runner action');
    }
  }

  Future<void> stopAll() async {
    for (final h in _active.values) {
      await h.stop();
    }
  }

  Future<void> dispose() async {
    await stopAll();
    await _logs.close();
    await _statuses.close();
  }
}
