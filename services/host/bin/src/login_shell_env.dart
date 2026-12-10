import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Gives the Host the user's real `PATH`, however it was started.
///
/// launchd, apps opened from Finder, launcher apps and agent shells start
/// processes with a minimal `PATH` (`/usr/bin:/bin:/usr/sbin:/sbin`), so
/// the Host could not find `claude` (`~/.local/bin`) or Homebrew tools such
/// as `codex` (`/opt/homebrew/bin`). Dart cannot change its own environment
/// for the processes it later spawns, so [relaunchIfNeeded] asks the login
/// shell for its `PATH` once and runs the Host again as a child with it,
/// forwarding signals and the exit code. Every process the Host starts
/// (provider CLIs, git, flutter, and what those start) then inherits it.
///
/// This is the default; nothing that starts the Host has to know about it.
/// It is skipped when the starter already resolved the `PATH` (the desktop
/// app sets [resolvedVar]) or with [optOutFlag].
class LoginShellEnv {
  LoginShellEnv._();

  /// Formerly required to turn the relaunch on; still accepted (and
  /// removed) so existing launch configurations keep working.
  static const flag = '--login-path';

  /// Keeps the Host on the `PATH` it was started with.
  static const optOutFlag = '--no-login-path';

  /// Set in the child so it doesn't relaunch again.
  static const resolvedVar = 'CODEFUSION_LOGIN_PATH_RESOLVED';

  /// Where the child's `PATH` came from, for the Host log.
  static const sourceVar = 'CODEFUSION_PATH_SOURCE';

  /// Whether to relaunch, and the arguments without this class's flags.
  ///
  /// Never on Windows: every program there gets the user's full `PATH`
  /// from the registry, and there is no login shell to ask.
  static ({bool relaunch, List<String> args}) plan(
    List<String> args,
    Map<String, String> env, {
    bool? isWindows,
  }) {
    final rest = [
      for (final a in args)
        if (a != flag && a != optOutFlag) a,
    ];
    final relaunch =
        !(isWindows ?? Platform.isWindows) &&
        !args.contains(optOutFlag) &&
        env[resolvedVar] != '1';
    return (relaunch: relaunch, args: rest);
  }

  /// A one-line description of the Host's `PATH` and where it came from.
  static String describe(Map<String, String> env) {
    final source = switch (env[sourceVar]) {
      'login-shell' => 'from the login shell',
      'fallback' => 'login shell unavailable; current PATH plus common folders',
      _ when env[resolvedVar] == '1' => 'resolved by the app that started it',
      _ when Platform.isWindows => 'the Windows user PATH',
      _ => 'inherited unchanged ($optOutFlag)',
    };
    return 'tool PATH ($source): ${env['PATH'] ?? ''}';
  }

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

  /// Joins [loginPath] (may be null when the shell failed), [currentPath]
  /// and [fallbackDirs] into one `PATH`, first occurrence wins, blanks
  /// dropped.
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
  /// also contain login banners; `null` when it is missing or empty.
  static String? extract(String output) {
    final s = output.indexOf(_start);
    if (s < 0) return null;
    final e = output.indexOf(_end, s + _start.length);
    if (e < 0) return null;
    final path = output.substring(s + _start.length, e).trim();
    return path.isEmpty ? null : path;
  }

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

  /// Runs the user's login shell once to read its `PATH`. Best effort:
  /// `null` on failure or after [timeout] (which also covers reading its
  /// output: a background job from an rc file can keep stdout open).
  static Future<String?> read({
    String? shell,
    Duration timeout = const Duration(seconds: 5),
    Future<Process> Function(String, List<String>)? start,
  }) async {
    final sh = (shell == null || shell.isEmpty)
        ? (Platform.environment['SHELL'] ?? '/bin/zsh')
        : shell;
    Process? proc;
    try {
      proc = await (start ?? _spawn)(sh, shellArgs(sh));
      // No stdin: an interactive shell without a terminal must not wait
      // for input. Job-control warnings go to stderr, which is ignored.
      proc.stdin.close().ignore();
      const decoder = Utf8Decoder(allowMalformed: true);
      final results = await Future.wait<Object>([
        proc.exitCode,
        proc.stdout.transform(decoder).join(),
        proc.stderr.drain<void>().then((_) => ''),
      ]).timeout(timeout);
      if (results[0] != 0) return null;
      return extract(results[1] as String);
    } catch (_) {
      proc?.kill(ProcessSignal.sigkill);
      return null;
    }
  }

  static Future<Process> _spawn(String shell, List<String> args) =>
      Process.start(shell, args, runInShell: false);

  /// Unless [plan] says not to: resolves the `PATH`, runs the Host again as
  /// a child with it, and exits with the child's code. Returns the
  /// arguments to use otherwise (this class's flags removed).
  static Future<List<String>> relaunchIfNeeded(List<String> args) async {
    final env = Platform.environment;
    final (:relaunch, args: rest) = plan(args, env);
    if (!relaunch) return rest;

    final login = await read();
    final path = merge(
      loginPath: login,
      currentPath: env['PATH'],
      home: env['HOME'] ?? '',
    );
    final exe = Platform.resolvedExecutable;
    // Compiled Host: run the executable itself. `dart run`: run the
    // script with the same Dart VM.
    final compiled = !exe.endsWith('/dart');
    final child = await Process.start(
      exe,
      [if (!compiled) Platform.script.toFilePath(), ...rest],
      environment: {
        'PATH': path,
        resolvedVar: '1',
        sourceVar: login == null ? 'fallback' : 'login-shell',
      },
      runInShell: false,
      mode: ProcessStartMode.inheritStdio,
    );
    for (final signal in [ProcessSignal.sigterm, ProcessSignal.sigint]) {
      signal.watch().listen((s) => child.kill(s));
    }
    exit(await child.exitCode);
  }
}
