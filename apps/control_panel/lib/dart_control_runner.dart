import 'dart:async';
import 'dart:io';

import 'package:codefusion_control/control_script.dart';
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
  }) : _platform = platform ?? PlatformCommands.current,
       _baseEnv = environment ?? Platform.environment {
    final home = homeDir ?? _platform.env.home;
    _homeDir = home.isEmpty ? Directory.systemTemp.path : home;
  }

  final String checkout;
  final PlatformCommands _platform;
  late final String _homeDir;
  final Map<String, String> _baseEnv;

  static const _maxLogBytes = 5 * 1024 * 1024;

  String get _sep => Platform.pathSeparator;
  String get _logDir => '$_homeDir$_sep.codefusion';
  File get _hostPidFile => File('$_logDir${_sep}host.pid');
  File get _appPidFile => File('$_logDir${_sep}app_flutter_run.pid');
  File get _hostLogFile => File('$_logDir${_sep}host.log');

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

  /// Whether `ps -o stat=` output describes a live process: it exists, and
  /// isn't a zombie (state `Z`), which has exited but not been reaped.
  static bool isRunningState(String psStat, {required int exitCode}) {
    final stat = psStat.trim();
    return exitCode == 0 && stat.isNotEmpty && !stat.startsWith('Z');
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
      'start' => _chain([() => _startHost(env), () => _startApp(env)]),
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
    if (appRunning) {
      appState = 'up';
    } else if (await _isPidAlive(_readPid(_appPidFile))) {
      appState = 'starting';
    } else {
      // `flutter run` ended without the app (a build error, or it was
      // quit): forget it, so the panel stops saying "Starting…".
      _deleteQuietly(_appPidFile);
      appState = 'down';
    }
    return (
      exitCode: 0,
      output: 'server=${hostUp ? 'up' : 'down'} app=$appState',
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
    final flutter = _command('flutter', ['run', '-d', _flutterDevice], env);
    final proc = await Process.start(
      flutter.executable,
      flutter.arguments,
      workingDirectory: checkout,
      environment: flutter.environmentFor(env),
      mode: ProcessStartMode.detached,
      runInShell: false,
    );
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

  Future<bool> _isPidAlive(int? pid) async {
    if (pid == null) return false;
    try {
      if (Platform.isWindows) {
        final r = await Process.run('tasklist', [
          '/FI',
          'PID eq $pid',
          '/NH',
        ], runInShell: false);
        return r.exitCode == 0 && '${r.stdout}'.contains('$pid');
      }
      // `kill -0` also succeeds for a zombie: a `flutter run` that exited
      // but that this panel (its parent) never reaped. That kept the app
      // "Starting…" for days with every app button disabled.
      final r = await Process.run('/bin/ps', [
        '-o',
        'stat=',
        '-p',
        '$pid',
      ], runInShell: false);
      return isRunningState('${r.stdout}', exitCode: r.exitCode);
    } catch (_) {
      return false;
    }
  }

  /// `pgrep -f` pattern for the desktop app's process. macOS: any
  /// CodeFusion.app (the debug build in this checkout, a release build, or
  /// the one in /Applications), not "CodeFusion Control.app".
  String get _appPattern =>
      Platform.isMacOS ? macAppPattern : '$checkout/build/linux/';

  static const macAppPattern = r'CodeFusion\.app/Contents/MacOS/CodeFusion$';

  Future<bool> _isAppRunning() async {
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
