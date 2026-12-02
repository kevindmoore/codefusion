import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';

class ManagedProcessHandle {
  ManagedProcessHandle({
    required this.config,
    required this._process,
    required void Function(ProcessLogEvent) onLog,
    required this._onStatus,
  }) : startedAt = DateTime.now().toUtc() {
    _attach(onLog);
  }

  final RunnerConfig config;
  final Process _process;
  final void Function(ProcessStatus) _onStatus;
  final DateTime startedAt;
  DateTime? endedAt;
  int? exitCode;
  ProcessStatus status = ProcessStatus.running;
  final _done = Completer<int>();

  Future<int> get done => _done.future;
  int get pid => _process.pid;

  void writeStdin(String input) {
    if (status == ProcessStatus.running) {
      _process.stdin.writeln(input);
    }
  }

  void _attach(void Function(ProcessLogEvent) onLog) {
    _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          onLog(
            ProcessLogEvent(
              processId: config.id,
              isError: false,
              line: line,
              timestamp: DateTime.now().toUtc(),
            ),
          );
        });
    _process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          onLog(
            ProcessLogEvent(
              processId: config.id,
              isError: true,
              line: line,
              timestamp: DateTime.now().toUtc(),
            ),
          );
        });

    Timer? timer;
    if (config.timeoutSeconds != null) {
      timer = Timer(Duration(seconds: config.timeoutSeconds!), () {
        if (status == ProcessStatus.running) {
          status = ProcessStatus.timedOut;
          _onStatus(status);
          _process.kill(ProcessSignal.sigterm);
        }
      });
    }

    _process.exitCode.then((code) {
      timer?.cancel();
      endedAt = DateTime.now().toUtc();
      exitCode = code;
      if (status == ProcessStatus.running) {
        status = code == 0 ? ProcessStatus.completed : ProcessStatus.failed;
        _onStatus(status);
      }
      if (!_done.isCompleted) _done.complete(code);
    });
  }

  Future<void> stop() async {
    if (status != ProcessStatus.running) return;
    status = ProcessStatus.cancelled;
    _onStatus(status);
    _process.kill(ProcessSignal.sigterm);
    await _done.future.timeout(
      const Duration(seconds: 3),
      onTimeout: () {
        _process.kill(ProcessSignal.sigkill);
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
    final process = await Process.start(
      config.executable,
      config.arguments,
      workingDirectory: config.workingDirectory,
      environment: config.environment.isEmpty ? null : config.environment,
      runInShell: false,
    );
    final handle = ManagedProcessHandle(
      config: config,
      process: process,
      onLog: _logs.add,
      onStatus: (s) => _statuses.add((config.id, s)),
    );
    _active[config.id] = handle;
    _statuses.add((config.id, ProcessStatus.running));
    return handle;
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

  Future<bool> executeAction(String runnerId, String action) async {
    switch (action) {
      case 'hotReload':
        writeStdin(runnerId, 'r');
        return true;
      case 'hotRestart':
        writeStdin(runnerId, 'R');
        return true;
      case 'restart':
        return (await restart(runnerId)) != null;
      case 'stop':
        await stop(runnerId);
        return true;
      default:
        throw UnsupportedError('Unknown runner action: $action');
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
