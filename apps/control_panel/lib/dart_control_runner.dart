import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_control/control_script.dart';
import 'package:codefusion_control/hot_restarter.dart';
import 'package:core/io.dart';

/// Pure-Dart cross-platform controller for starting, stopping, and checking
/// the CodeFusion Host ("server") and desktop app without relying on `zsh`,
/// `curl`, or shell scripts. Platform commands go through
/// [PlatformCommands].
class DartControlRunner {
  DartControlRunner(
    this.checkout, {
    String? homeDir,
    Map<String, String>? environment,
    PlatformCommands? platform,
    Future<bool> Function()? isAppRunning,
  }) : _platform = platform ?? PlatformCommands.current,
       _appRunningOverride = isAppRunning,
       _baseEnv = environment ?? Platform.environment {
    final home = homeDir ?? _platform.env.home;
    _homeDir = home.isEmpty ? Directory.systemTemp.path : home;
  }

  final String checkout;
  final PlatformCommands _platform;
  late final String _homeDir;
  final Map<String, String> _baseEnv;

  /// Replaces the check for the desktop app's process in tests.
  final Future<bool> Function()? _appRunningOverride;

  static const _maxLogBytes = 5 * 1024 * 1024;

  String get _sep => Platform.pathSeparator;
  String get _logDir => '$_homeDir$_sep.codefusion';
  File get _hostPidFile => File('$_logDir${_sep}host.pid');
  File get _appPidFile => File('$_logDir${_sep}app_flutter_run.pid');
  File get _hostLogFile => File('$_logDir${_sep}host.log');

  /// What the last `flutter run` printed.
  File get _appLogFile => File('$_logDir${_sep}app.log');

  late final _hotRestarter = HotRestarter(
    pidFile: File('$_logDir${_sep}app_hot_restart.pid'),
    logFile: _appLogFile,
  );

  /// Parses simple `KEY=VALUE` lines from a `.env` file.
  static Map<String, String> parseDotEnv(String content) {
    final result = <String, String>{};
    for (final rawLine in content.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final normalized = line.startsWith('export ')
          ? line.substring(7).trimLeft()
          : line;
      final eq = normalized.indexOf('=');
      if (eq <= 0) continue;
      final key = normalized.substring(0, eq).trim();
      var value = normalized.substring(eq + 1).trim();
      if (value.length >= 2 &&
          ((value.startsWith('"') && value.endsWith('"')) ||
              (value.startsWith("'") && value.endsWith("'")))) {
        value = value.substring(1, value.length - 1);
      }
      result[key] = value;
    }
    return result;
  }

  /// Rotates [logFile] to `<path>.1` when it reaches [maxBytes].
  static void rotateLogIfNeeded(File logFile, {int maxBytes = _maxLogBytes}) {
    if (!logFile.existsSync()) return;
    if (logFile.lengthSync() >= maxBytes) {
      logFile.renameSync('${logFile.path}.1');
    }
  }

  /// Checks `http://127.0.0.1:<port>/health` using `dart:io` [HttpClient].
  static Future<bool> checkHostHealth(
    int port, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final req = await client
          .getUrl(Uri.parse('http://127.0.0.1:$port/health'))
          .timeout(timeout);
      final res = await req.close().timeout(timeout);
      await res.drain<void>().timeout(timeout);
      return res.statusCode == 200;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Map<String, String> _loadEnv() {
    final env = <String, String>{..._baseEnv};
    final dotEnv = File('$checkout$_sep.env');
    if (dotEnv.existsSync()) {
      env.addAll(parseDotEnv(dotEnv.readAsStringSync()));
    }
    final extraBins = _candidateBinDirs();
    final pathSep = _platform.env.pathListSeparator;
    // Windows spells it `Path`, and a copied map no longer ignores case:
    // keep whichever spelling is there, so there is exactly one.
    final pathKey = _platform.env.isWindows
        ? env.keys.firstWhere(
            (k) => k.toUpperCase() == 'PATH',
            orElse: () => 'PATH',
          )
        : 'PATH';
    final currentPath = env[pathKey] ?? '';
    final existing = currentPath.split(pathSep).where((p) => p.isNotEmpty);
    final merged = <String>[...existing];
    for (final dir in extraBins) {
      if (!merged.contains(dir) && Directory(dir).existsSync()) {
        merged.add(dir);
      }
    }
    env[pathKey] = merged.join(pathSep);
    return env;
  }

  List<String> _candidateBinDirs() {
    if (Platform.isWindows) {
      return [
        '$_homeDir\\flutter\\bin',
        'C:\\src\\flutter\\bin',
        '$_homeDir\\fvm\\default\\bin',
      ];
    }
    return [
      '$_homeDir/flutter/bin',
      '$_homeDir/fvm/default/bin',
      '$_homeDir/development/flutter/bin',
      '/opt/homebrew/bin',
      '/usr/local/bin',
    ];
  }

  /// How to start [name] with [args] using [env]'s `PATH`; on Windows
  /// `flutter.bat` runs through `cmd.exe` safely (see [ProcessCommand]).
  ProcessCommand _command(
    String name,
    List<String> args,
    Map<String, String> env,
  ) => ProcessCommand.resolve(
    name,
    args,
    platform: PlatformEnv(environment: env, isWindows: _platform.env.isWindows),
  );

  int _port(Map<String, String> env) =>
      int.tryParse(env['CODEFUSION_HOST_PORT'] ?? '') ?? 7420;

  String get _flutterDevice => Platform.isMacOS
      ? 'macos'
      : Platform.isWindows
      ? 'windows'
      : 'linux';

  Future<ScriptResult> call(String command) async {
    Directory(_logDir).createSync(recursive: true);
    final env = _loadEnv();
    return switch (command) {
      'status' => _status(env),
      'server-start' => _startHost(env),
      'server-stop' => _stopHost(env),
      'server-restart' ||
      'server' => _chain([() => _stopHost(env), () => _startHost(env)]),
      'app-start' => _startApp(env),
      'app-stop' => _stopApp(),
      'app-restart' || 'app' => _chain([_stopApp, () => _startApp(env)]),
      'app-hot-restart' => _hotRestarter.restart(),
      'start' => _chain([() => _startHost(env), () => _startApp(env)]),
      'restart' => _chain([
        () => _stopAll(env),
        () => _startHost(env),
        () => _startApp(env),
      ]),
      'stop' => _stopAll(env),
      _ => (exitCode: 2, output: 'Unknown command: $command'),
    };
  }

  Future<ScriptResult> _chain(
    List<Future<ScriptResult> Function()> steps,
  ) async {
    final out = <String>[];
    for (final step in steps) {
      final r = await step();
      if (r.output.isNotEmpty) out.add(r.output);
      if (r.exitCode != 0) {
        return (exitCode: r.exitCode, output: out.join('\n'));
      }
    }
    return (exitCode: 0, output: out.join('\n'));
  }

  Future<ScriptResult> _stopAll(Map<String, String> env) async {
    final a = await _stopApp();
    final h = await _stopHost(env);
    final lines = [
      if (a.output.isNotEmpty) a.output,
      if (h.output.isNotEmpty) h.output,
    ];
    return (
      exitCode: h.exitCode != 0 ? h.exitCode : a.exitCode,
      output: lines.join('\n'),
    );
  }

  Future<ScriptResult> _status(Map<String, String> env) async {
    final hostUp = await checkHostHealth(_port(env));
    final appRunning = await _isAppRunning();
    final String appState;
    String? appError;
    if (appRunning) {
      appState = 'up';
    } else if (await _isPidAlive(_readPid(_appPidFile))) {
      appState = 'starting';
    } else {
      // `flutter run` ended without the app (a build error, or it was
      // quit): forget it, so the panel stops saying "Starting…".
      if (_appPidFile.existsSync()) appError = _appStartError();
      _deleteQuietly(_appPidFile);
      appState = 'down';
    }
    final hot = appRunning && await _hotRestarter.isReady();
    return (
      exitCode: 0,
      output: [
        'server=${hostUp ? 'up' : 'down'} app=$appState',
        if (HotRestarter.isSupported) 'hot=${hot ? 'yes' : 'no'}',
        if (appError != null)
          'app-error=The app did not start (see ${_appLogFile.path}): '
              '$appError',
      ].join('\n'),
    );
  }

  String? _appStartError() {
    try {
      final log = _appLogFile.readAsBytesSync();
      return startErrorIn(utf8.decode(log, allowMalformed: true));
    } catch (_) {
      return 'no output was saved.';
    }
  }

  /// Why the `flutter run` that printed [log] ended before the app was up,
  /// or `null` when the app did start (and was quit later).
  static String? startErrorIn(String log) {
    if (log.contains('Flutter run key commands.')) return null;
    final lines = log
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return 'flutter run printed nothing.';
    final error = RegExp(r'\b(error|exception)\b', caseSensitive: false);
    return lines.firstWhere(error.hasMatch, orElse: () => lines.last);
  }

  /// [command] with everything it prints added to [log].
  ProcessCommand _loggedTo(File log, ProcessCommand command) {
    final line = command.environment[ProcessCommand.lineVariable];
    if (line != null) {
      // `flutter.bat` already runs through `cmd.exe`, which can redirect.
      return ProcessCommand(
        command.executable,
        command.arguments,
        environment: {
          ...command.environment,
          ProcessCommand.lineVariable: '$line >>"${log.path}" 2>&1',
        },
      );
    }
    final (executable, arguments) = _platform.backgroundCommand(
      command.executable,
      command.arguments,
      log.path,
    );
    return ProcessCommand(
      executable,
      arguments,
      environment: command.environment,
    );
  }

  Future<ScriptResult> _startHost(Map<String, String> env) async {
    final port = _port(env);
    if (await checkHostHealth(port)) {
      return (exitCode: 0, output: 'The Host is already running.');
    }
    rotateLogIfNeeded(_hostLogFile);
    final dart = _command('dart', const [
      'run',
      'bin/codefusion_host.dart',
    ], env);
    final hostEnv = <String, String>{
      ...env,
      'CODEFUSION_HOST_LOG': _hostLogFile.path,
    };
    final proc = await Process.start(
      dart.executable,
      dart.arguments,
      workingDirectory: '$checkout${_sep}services${_sep}host',
      environment: dart.environmentFor(hostEnv),
      mode: ProcessStartMode.detached,
      runInShell: false,
    );
    _hostPidFile.writeAsStringSync('${proc.pid}\n');

    for (var i = 0; i < 60; i++) {
      if (await checkHostHealth(port)) {
        return (exitCode: 0, output: 'Host is up.');
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    return (
      exitCode: 1,
      output: 'The Host did not start. See ${_hostLogFile.path}',
    );
  }

  Future<ScriptResult> _stopHost(Map<String, String> env) async {
    final port = _port(env);
    final pid = _readPid(_hostPidFile);
    if (pid != null) {
      _platform.stop(pid);
      _deleteQuietly(_hostPidFile);
    }
    if (await checkHostHealth(port)) {
      await _killMatchingProcesses([
        'bin/codefusion_host.dart',
        'CodeFusionHost/bin/codefusion_host',
        'scripts/start_tunnel.sh',
      ]);
      await _killListeningOnPort(port);
    }
    for (var i = 0; i < 20; i++) {
      if (!await checkHostHealth(port)) {
        return (exitCode: 0, output: 'Host stopped.');
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return (exitCode: 1, output: 'The Host is still answering on port $port.');
  }

  Future<ScriptResult> _startApp(Map<String, String> env) async {
    if (await _isAppRunning()) {
      return (exitCode: 0, output: 'The app is already running.');
    }
    if (await _isPidAlive(_readPid(_appPidFile))) {
      return (exitCode: 0, output: 'App is already starting.');
    }
    _appLogFile.writeAsStringSync('');
    _hotRestarter.clear();
    final flutter = _loggedTo(
      _appLogFile,
      _command('flutter', [
        'run',
        '-d',
        _flutterDevice,
        ..._hotRestarter.runArguments,
      ], env),
    );
    final proc = await Process.start(
      flutter.executable,
      flutter.arguments,
      workingDirectory: checkout,
      environment: flutter.environmentFor(env),
      // A detached process on Windows has no console, so Windows gives the
      // `dart.exe` that flutter.bat starts a new one and its output never
      // reaches the log. A normal child also outlives this panel there.
      mode: _platform.env.isWindows
          ? ProcessStartMode.normal
          : ProcessStartMode.detached,
      runInShell: false,
    );
    if (_platform.env.isWindows) {
      unawaited(proc.stdin.close().catchError((_) {}));
      unawaited(proc.stdout.drain<void>());
      unawaited(proc.stderr.drain<void>());
    }
    _appPidFile.writeAsStringSync('${proc.pid}\n');
    return (exitCode: 0, output: 'App is starting…');
  }

  Future<ScriptResult> _stopApp() async {
    final pid = _readPid(_appPidFile);
    if (pid != null) {
      _platform.stop(pid);
      _deleteQuietly(_appPidFile);
    }
    await _killAppBinary();
    for (var i = 0; i < 20; i++) {
      if (!await _isAppRunning()) {
        return (exitCode: 0, output: 'App stopped.');
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return (exitCode: 1, output: 'The app is still running.');
  }

  int? _readPid(File file) {
    if (!file.existsSync()) return null;
    return int.tryParse(file.readAsStringSync().trim());
  }

  void _deleteQuietly(File file) {
    try {
      if (file.existsSync()) file.deleteSync();
    } catch (_) {}
  }

  /// A zombie (a `flutter run` that exited but this panel never collected)
  /// counts as gone: [PlatformCommands.processName] skips it.
  Future<bool> _isPidAlive(int? pid) async =>
      pid != null && await _platform.processName(pid) != null;

  /// `pgrep -f` pattern for the desktop app's process. macOS: any
  /// CodeFusion.app (the debug build in this checkout, a release build, or
  /// the one in /Applications), not "CodeFusion Control.app".
  String get _appPattern =>
      Platform.isMacOS ? macAppPattern : '$checkout/build/linux/';

  static const macAppPattern = r'CodeFusion\.app/Contents/MacOS/CodeFusion$';

  Future<bool> _isAppRunning() async {
    final override = _appRunningOverride;
    if (override != null) return override();
    try {
      if (Platform.isWindows) {
        final r = await Process.run('tasklist', [
          '/FI',
          'IMAGENAME eq codefusion.exe',
          '/NH',
        ], runInShell: false);
        return r.exitCode == 0 &&
            '${r.stdout}'.toLowerCase().contains('codefusion.exe');
      }
      final r = await Process.run('pgrep', [
        '-f',
        _appPattern,
      ], runInShell: false);
      return r.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<void> _killAppBinary() async {
    try {
      if (Platform.isWindows) {
        await Process.run('taskkill', [
          '/F',
          '/IM',
          'codefusion.exe',
        ], runInShell: false);
        return;
      }
      await Process.run('pkill', ['-f', _appPattern], runInShell: false);
    } catch (_) {}
  }

  Future<void> _killMatchingProcesses(List<String> patterns) async {
    if (Platform.isWindows) return;
    for (final p in patterns) {
      try {
        await Process.run('pkill', ['-f', p], runInShell: false);
      } catch (_) {}
    }
  }

  Future<void> _killListeningOnPort(int port) async {
    for (final pid in await _platform.listeningPids(port)) {
      _platform.stop(pid);
    }
  }
}
