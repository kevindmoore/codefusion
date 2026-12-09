import 'dart:async';
import 'dart:io';

import 'package:codefusion_control/control_script.dart';

/// Pure-Dart cross-platform controller for starting, stopping, and checking
/// the CodeFusion Host ("server") and desktop app without relying on `zsh`,
/// `curl`, or shell scripts.
class DartControlRunner {
  DartControlRunner(
    this.checkout, {
    String? homeDir,
    Map<String, String>? environment,
  }) : _homeDir =
           homeDir ??
           Platform.environment['HOME'] ??
           Platform.environment['USERPROFILE'] ??
           Directory.systemTemp.path,
       _baseEnv = environment ?? Platform.environment;

  final String checkout;
  final String _homeDir;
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
    final pathSep = Platform.isWindows ? ';' : ':';
    final currentPath = env['PATH'] ?? '';
    final existing = currentPath.split(pathSep).where((p) => p.isNotEmpty);
    final merged = <String>[...existing];
    for (final dir in extraBins) {
      if (!merged.contains(dir) && Directory(dir).existsSync()) {
        merged.add(dir);
      }
    }
    env['PATH'] = merged.join(pathSep);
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

  String _resolveTool(String name, Map<String, String> env) {
    final names = Platform.isWindows
        ? ['$name.bat', '$name.exe', name]
        : [name];
    final pathSep = Platform.isWindows ? ';' : ':';
    for (final dir in (env['PATH'] ?? '').split(pathSep)) {
      if (dir.isEmpty) continue;
      for (final candidate in names) {
        final full = '$dir$_sep$candidate';
        if (File(full).existsSync()) return full;
      }
    }
    return names.first;
  }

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
    final appState = appRunning
        ? 'up'
        : (await _isPidAlive(_readPid(_appPidFile)) ? 'starting' : 'down');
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
    final dart = _resolveTool('dart', env);
    final hostEnv = <String, String>{
      ...env,
      'CODEFUSION_HOST_LOG': _hostLogFile.path,
    };
    final proc = await Process.start(
      dart,
      const ['run', 'bin/codefusion_host.dart'],
      workingDirectory: '$checkout${_sep}services${_sep}host',
      environment: hostEnv,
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
      Process.killPid(pid);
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
    final flutter = _resolveTool('flutter', env);
    final proc = await Process.start(
      flutter,
      ['run', '-d', _flutterDevice],
      workingDirectory: checkout,
      environment: env,
      mode: ProcessStartMode.detached,
      runInShell: false,
    );
    _appPidFile.writeAsStringSync('${proc.pid}\n');
    return (exitCode: 0, output: 'App is starting…');
  }

  Future<ScriptResult> _stopApp() async {
    final pid = _readPid(_appPidFile);
    if (pid != null) {
      Process.killPid(pid);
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
      final r = await Process.run('/bin/kill', [
        '-0',
        '$pid',
      ], runInShell: false);
      return r.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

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
      final pattern = Platform.isMacOS
          ? '$checkout/build/macos/Build/Products/Debug/CodeFusion.app/Contents/MacOS/CodeFusion'
          : '$checkout/build/linux/';
      final r = await Process.run('pgrep', ['-f', pattern], runInShell: false);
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
      final pattern = Platform.isMacOS
          ? '$checkout/build/macos/Build/Products/Debug/CodeFusion.app/Contents/MacOS/CodeFusion'
          : '$checkout/build/linux/';
      await Process.run('pkill', ['-f', pattern], runInShell: false);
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
    try {
      if (Platform.isWindows) {
        final r = await Process.run('netstat', ['-ano'], runInShell: false);
        final re = RegExp(r':$port\s+\S+\s+LISTENING\s+(\d+)');
        for (final m in re.allMatches('${r.stdout}')) {
          final pid = int.tryParse(m.group(1) ?? '');
          if (pid != null) Process.killPid(pid);
        }
        return;
      }
      final r = await Process.run('lsof', [
        '-ti',
        'tcp:$port',
        '-sTCP:LISTEN',
      ], runInShell: false);
      if (r.exitCode != 0) return;
      for (final line in '${r.stdout}'.split('\n')) {
        final pid = int.tryParse(line.trim());
        if (pid != null) Process.killPid(pid);
      }
    } catch (_) {}
  }
}
