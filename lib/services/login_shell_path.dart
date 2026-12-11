import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Runs a command and returns its exit code and stdout; replaceable in
/// tests.
typedef ShellRunner = Future<({int exitCode, String stdout})> Function(
  String executable,
  List<String> args,
  Duration timeout,
);

/// The user's real `PATH` for the Host the app starts.
///
/// An app opened from Finder or the Dock gets a minimal `PATH`
/// (`/usr/bin:/bin:/usr/sbin:/sbin`), and so would the Host it starts: it
/// could not find `claude` (`~/.local/bin`) or Homebrew tools such as
/// `cloudflared`, `git` and `flutter` (`/opt/homebrew/bin`,
/// `/usr/local/bin`). The login shell knows the user's `PATH`, so it is
/// asked once; common install folders are added in case that fails.
///
/// The Host has the same logic for the login item
/// (`services/host/bin/src/login_shell_env.dart`).
class LoginShellPath {
  LoginShellPath({
    Map<String, String>? environment,
    ShellRunner? runner,
    bool? isWindows,
    this.timeout = const Duration(seconds: 5),
  }) : _env = environment ?? Platform.environment,
       _runner = runner ?? _run,
       _isWindows = isWindows ?? Platform.isWindows;

  final Map<String, String> _env;

  /// Windows has no login shell: an app started from the Start menu
  /// already has the user's `PATH`, so it is used as it is.
  final bool _isWindows;
  final ShellRunner _runner;
  final Duration timeout;
  Future<String>? _resolved;

  static const _start = '__CF_PATH_START__';
  static const _end = '__CF_PATH_END__';

  /// Folders added when missing, in this order, after the login shell's.
  static List<String> fallbackDirs(String home) => [
    if (home.isNotEmpty) '$home/.local/bin',
    '/opt/homebrew/bin',
    '/opt/homebrew/sbin',
    '/usr/local/bin',
    '/usr/bin',
    '/bin',
    '/usr/sbin',
    '/sbin',
  ];

  /// Joins [loginPath] (null when the shell failed), [currentPath] and
  /// [fallbackDirs] into one `PATH`; first occurrence wins, blanks dropped.
  static String merge({
    required String? loginPath,
    required String? currentPath,
    required String home,
  }) {
    final seen = <String>{};
    final out = <String>[];
    for (final source in [
      ...?loginPath?.split(':'),
      ...?currentPath?.split(':'),
      ...fallbackDirs(home),
    ]) {
      final dir = source.trim();
      if (dir.isEmpty || !seen.add(dir)) continue;
      out.add(dir);
    }
    return out.join(':');
  }

  /// Pulls the `PATH` printed between markers out of shell output that may
  /// also contain login banners; `null` when missing or empty.
  static String? extract(String output) {
    final s = output.indexOf(_start);
    if (s < 0) return null;
    final e = output.indexOf(_end, s + _start.length);
    if (e < 0) return null;
    final path = output.substring(s + _start.length, e).trim();
    return path.isEmpty ? null : path;
  }

  /// The merged `PATH`, resolved once per instance.
  Future<String> resolve() => _resolved ??= _resolve();

  /// The shell arguments that print `PATH` between markers. zsh and bash
  /// run as interactive login shells (`-i -l`), so `PATH` set in
  /// `~/.zshrc` / `~/.bashrc` (nvm, bun, pyenv...) is included; other
  /// shells only as login shells.
  static List<String> shellArgs(String shell) {
    final name = shell.split('/').last;
    return [
      if (name == 'zsh' || name == 'bash') '-i',
      '-l',
      '-c',
      'printf "%s%s%s" "$_start" "\$PATH" "$_end"',
    ];
  }

  Future<String> _resolve() async {
    if (_isWindows) return _env['PATH'] ?? _env['Path'] ?? '';
    final env = _env['SHELL'];
    final shell = (env == null || env.isEmpty) ? '/bin/zsh' : env;
    String? login;
    try {
      final result = await _runner(shell, shellArgs(shell), timeout);
      if (result.exitCode == 0) login = extract(result.stdout);
    } catch (_) {
      // Fall back to the current PATH plus the common folders.
    }
    return merge(
      loginPath: login,
      currentPath: _env['PATH'],
      home: _env['HOME'] ?? '',
    );
  }

  static Future<({int exitCode, String stdout})> _run(
    String executable,
    List<String> args,
    Duration timeout,
  ) => runProcess(
    () => Process.start(executable, args, runInShell: false),
    timeout,
  );

  /// Starts a process with stdin closed (an interactive shell without a
  /// terminal must not wait for input) and returns its exit code and
  /// stdout. [timeout] covers the exit and reading both pipes, since a
  /// background job from an rc file can keep stdout open after the shell
  /// exits; on expiry the process is killed and [TimeoutException] thrown.
  static Future<({int exitCode, String stdout})> runProcess(
    Future<Process> Function() start,
    Duration timeout,
  ) async {
    final proc = await start();
    proc.stdin.close().ignore();
    const decoder = Utf8Decoder(allowMalformed: true);
    try {
      final results = await Future.wait<Object>([
        proc.exitCode,
        proc.stdout.transform(decoder).join(),
        proc.stderr.drain<void>().then((_) => ''),
      ]).timeout(timeout);
      return (exitCode: results[0] as int, stdout: results[1] as String);
    } on TimeoutException {
      proc.kill(ProcessSignal.sigkill);
      rethrow;
    }
  }
}
