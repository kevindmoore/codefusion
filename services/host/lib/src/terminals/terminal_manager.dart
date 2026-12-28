import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/terminals/conpty_process.dart';
import 'package:core/core.dart';
import 'package:core/io.dart';

/// Runs interactive shells for the Terminal panel.
///
/// Each shell gets a real pseudo-terminal from the system's `script` tool, so
/// prompts, colours, Ctrl-C, line editing and full-screen programs work
/// without native code in the Host. The shell's tty is recorded at start so
/// the window size can be changed later with `stty`. On Windows the shell
/// runs in a pseudo console instead ([ConPtyProcess]), which resizes itself.
class TerminalManager {
  TerminalManager({
    String? shell,
    List<String>? shellArgs,
    this.maxScrollback = 256 * 1024,
  }) : shell = shell ?? _defaultShell(),
       shellArgs =
           shellArgs ??
           (Platform.isWindows ? const ['-NoLogo'] : const ['-il']);

  /// The shell to run; the user's login shell unless given.
  final String shell;
  final List<String> shellArgs;

  /// Characters of recent output kept per shell to redraw it on reconnect.
  final int maxScrollback;

  final _sessions = <String, _Session>{};
  final _output = StreamController<(String, String)>.broadcast();
  final _exits = StreamController<(String, int)>.broadcast();
  int _counter = 0;

  /// `(terminalId, data)` for everything a shell prints.
  Stream<(String, String)> get output => _output.stream;

  /// `(terminalId, exitCode)` when a shell ends.
  Stream<(String, int)> get exits => _exits.stream;

  static bool get isSupported =>
      Platform.isMacOS || Platform.isLinux || Platform.isWindows;

  static String _defaultShell() => PlatformCommands.current.defaultShell;

  /// The Host's `PATH` plus the AI tools' install folders that exist and
  /// aren't on it, so `claude` runs in a terminal even when its installer
  /// didn't add its folder to `PATH` (Claude Code's on Windows doesn't).
  static String shellPath(PlatformEnv platform) {
    final sep = platform.pathListSeparator;
    final current = platform.env['PATH'] ?? '';
    String key(String dir) => platform.isWindows ? dir.toLowerCase() : dir;
    final have = {
      for (final d in current.split(sep))
        if (d.isNotEmpty) key(d),
    };
    final extra = [
      for (final d in platform.toolInstallDirs)
        if (!have.contains(key(d)) && Directory(d).existsSync()) d,
    ];
    return [if (current.isNotEmpty) current, ...extra].join(sep);
  }

  /// Every shell, with the output kept for it.
  List<(TerminalInfo, String)> list() => [
    for (final s in _sessions.values) (s.info, s.scrollback),
  ];

  TerminalInfo? info(String id) => _sessions[id]?.info;

  Future<TerminalInfo> open({
    required String projectId,
    required String workingDirectory,
    int cols = 80,
    int rows = 24,
  }) async {
    if (!isSupported) {
      throw UnsupportedError('Terminals need a macOS, Linux or Windows Host.');
    }
    if (!Directory(workingDirectory).existsSync()) {
      throw ArgumentError.value(
        workingDirectory,
        'workingDirectory',
        'Folder not found',
      );
    }
    final id = 'term-${DateTime.now().microsecondsSinceEpoch}-${++_counter}';
    if (Platform.isWindows) {
      final process = await ConPtyProcess.start(
        shell,
        shellArgs,
        workingDirectory: workingDirectory,
        environment: {
          // Windows spells it `Path`; keep one copy.
          for (final e in Platform.environment.entries)
            if (e.key.toUpperCase() != 'PATH') e.key: e.value,
          'PATH': shellPath(PlatformEnv.current),
        },
        cols: cols,
        rows: rows,
      );
      return _track(id, projectId, workingDirectory, process, null, null);
    }
    // A fresh private (0700) folder with an unguessable name: a predictable
    // file in the shared temp folder could be planted or swapped by another
    // local user, and the Host would run `stty` on whatever it names.
    final ttyDir = await Directory.systemTemp.createTemp('codefusion-tty-');
    final ttyFile = File('${ttyDir.path}/tty');
    // Record the tty, size it, then become the user's shell.
    const startup =
        r'tty > "$CF_TTY_FILE"; stty rows "$CF_ROWS" cols "$CF_COLS"; '
        r'exec "$CF_SHELL" $CF_SHELL_ARGS';
    final Process process;
    try {
      process = await Process.start(
        // stdin errors (typing into a shell that just exited) are caught
        // once the session is set up, below.
        '/usr/bin/script',
        Platform.isMacOS
            ? ['-q', '/dev/null', '/bin/sh', '-c', startup]
            : ['-qfec', startup, '/dev/null'],
        workingDirectory: workingDirectory,
        environment: {
          'PATH': shellPath(PlatformEnv.current),
          'TERM': 'xterm-256color',
          'COLORTERM': 'truecolor',
          'CF_TTY_FILE': ttyFile.path,
          'CF_ROWS': '$rows',
          'CF_COLS': '$cols',
          'CF_SHELL': shell,
          'CF_SHELL_ARGS': shellArgs.join(' '),
        },
        runInShell: false,
      );
    } catch (_) {
      await ttyDir.delete(recursive: true);
      rethrow;
    }
    return _track(id, projectId, workingDirectory, process, ttyDir, ttyFile);
  }

  TerminalInfo _track(
    String id,
    String projectId,
    String workingDirectory,
    Process process,
    Directory? ttyDir,
    File? ttyFile,
  ) {
    final session = _Session(
      TerminalInfo(
        id: id,
        projectId: projectId,
        workingDirectory: workingDirectory,
      ),
      process,
      ttyFile,
    );
    _sessions[id] = session;

    void emit(String data) {
      session.append(data, maxScrollback);
      _output.add((id, data));
    }

    unawaited(process.stdin.done.catchError((Object _) {}));
    const decoder = Utf8Decoder(allowMalformed: true);
    process.stdout.transform(decoder).listen(emit);
    process.stderr.transform(decoder).listen(emit);
    unawaited(
      process.exitCode.then((code) {
        session.info = session.info.exited(code);
        if (ttyDir != null && ttyDir.existsSync()) {
          ttyDir.deleteSync(recursive: true);
        }
        if (!_exits.isClosed) _exits.add((id, code));
      }),
    );
    return session.info;
  }

  /// Sends keystrokes (or pasted text) to the shell.
  void input(String id, String data) {
    final s = _require(id);
    if (!s.info.isRunning) return;
    s.process.stdin.add(utf8.encode(data));
  }

  /// Changes the shell's window size; full-screen programs redraw to fit.
  Future<void> resize(String id, int cols, int rows) async {
    final s = _require(id);
    if (!s.info.isRunning || cols < 1 || rows < 1) return;
    final process = s.process;
    if (process is ConPtyProcess) return process.resize(cols, rows);
    final tty = await s.tty();
    if (tty == null) return;
    await Process.run('stty', [
      Platform.isMacOS ? '-f' : '-F',
      tty,
      'rows',
      '$rows',
      'cols',
      '$cols',
    ]);
  }

  /// Forgets the output kept for the shell, except [keep] (the prompt). The
  /// shell itself is not touched.
  void clear(String id, {String keep = ''}) => _require(id).scrollback = keep;

  /// Ends the shell (and whatever it is running) and forgets it.
  Future<void> close(String id) async {
    final s = _sessions.remove(id);
    if (s == null || !s.info.isRunning) return;
    s.process.kill(ProcessSignal.sighup);
    final exited = await s.process.exitCode
        .timeout(const Duration(seconds: 2))
        .then<bool>((_) => true, onError: (_) => false);
    if (!exited) s.process.kill(ProcessSignal.sigkill);
  }

  Future<void> dispose() async {
    await Future.wait([for (final id in _sessions.keys.toList()) close(id)]);
    await _output.close();
    await _exits.close();
  }

  _Session _require(String id) =>
      _sessions[id] ??
      (throw ArgumentError.value(id, 'terminalId', 'Unknown terminal'));
}

class _Session {
  _Session(this.info, this.process, this.ttyFile);

  TerminalInfo info;
  final Process process;
  final File? ttyFile;
  String scrollback = '';
  String? _tty;

  void append(String data, int max) {
    final joined = scrollback + data;
    scrollback = joined.length > max
        ? joined.substring(joined.length - max)
        : joined;
  }

  /// The shell's tty, waiting briefly for it while the shell starts.
  Future<String?> tty() async {
    final file = ttyFile;
    if (file == null) return null;
    for (var i = 0; _tty == null && i < 40; i++) {
      if (file.existsSync()) {
        final text = file.readAsStringSync().trim();
        if (text.startsWith('/dev/')) _tty = text;
      }
      if (_tty == null) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
    return _tty;
  }
}
