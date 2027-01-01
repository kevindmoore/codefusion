import 'dart:convert';
import 'dart:io';

import 'package:codefusion_control/control_script.dart';

/// Hot restarts the desktop app by sending its `flutter run` a SIGUSR2.
///
/// That signal ends a process that isn't listening for it, so it is only sent
/// while [pidFile] is there: `flutter run --pid-file` writes the file once it
/// listens and deletes it when it stops. Windows has no such signal.
class HotRestarter {
  HotRestarter({
    required this.pidFile,
    required this.logFile,
    this.timeout = const Duration(seconds: 60),
  });

  final File pidFile;

  /// Where that `flutter run` prints.
  final File logFile;
  final Duration timeout;

  static bool get isSupported => !Platform.isWindows;

  /// What to add to `flutter run` so the app can be hot restarted.
  List<String> get runArguments =>
      isSupported ? ['--pid-file', pidFile.path] : const [];

  /// Forgets a file left by a `flutter run` that was killed.
  void clear() {
    try {
      if (pidFile.existsSync()) pidFile.deleteSync();
    } catch (_) {}
  }

  Future<bool> isReady() async => await _readyPid() != null;

  /// The listening `flutter run`, or null. Its command line has to name
  /// [pidFile]: a leftover file's pid may belong to another program by now.
  Future<int?> _readyPid() async {
    if (!isSupported) return null;
    try {
      final pid = int.tryParse(pidFile.readAsStringSync().trim());
      if (pid == null) return null;
      final r = await Process.run('/bin/ps', [
        '-ww',
        '-p',
        '$pid',
        '-o',
        'command=',
      ]);
      final listening = '${r.stdout}'.contains('--pid-file ${pidFile.path}');
      return r.exitCode == 0 && listening ? pid : null;
    } catch (_) {
      return null;
    }
  }

  Future<ScriptResult> restart() async {
    final pid = await _readyPid();
    if (pid == null) {
      return (
        exitCode: 1,
        output:
            'Hot restart needs an app started from this panel. Use Restart.',
      );
    }
    final start = logFile.existsSync() ? logFile.lengthSync() : 0;
    if (!Process.killPid(pid, ProcessSignal.sigusr2)) {
      return (exitCode: 1, output: 'Could not reach flutter run.');
    }
    final waited = Stopwatch()..start();
    while (waited.elapsed < timeout) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final result = resultIn(await _printedSince(start));
      if (result != null) return result;
      if (!await isReady()) {
        return (exitCode: 1, output: 'The app stopped during the hot restart.');
      }
    }
    return (
      exitCode: 1,
      output: 'The hot restart did not finish. See ${logFile.path}',
    );
  }

  Future<String> _printedSince(int start) async {
    if (!logFile.existsSync()) return '';
    final bytes = await logFile
        .openRead(start)
        .fold(<int>[], (all, part) => all..addAll(part));
    return utf8.decode(bytes, allowMalformed: true);
  }

  /// How the hot restart that printed [log] went, or null while it runs.
  /// Flutter says "Restarted application" even when the code didn't compile
  /// and the old code is still running, so a compile error is looked for
  /// first.
  static ScriptResult? resultIn(String log) {
    final done = RegExp(r'Restarted application in [\d,.]+\s?m?s')
        .firstMatch(log);
    if (done == null) return null;
    final error = RegExp(
      r'^.*\.dart:\d+:\d+: Error: .*$',
      multiLine: true,
    ).firstMatch(log.substring(0, done.start));
    if (error != null) {
      return (exitCode: 1, output: 'Not restarted: ${error.group(0)!.trim()}');
    }
    return (exitCode: 0, output: 'Hot restarted the app.');
  }
}
