import 'dart:io';

import 'package:core/src/io/platform_env.dart';

/// A program and its arguments, ready for `Process.start(..., runInShell:
/// false)`, with each argument reaching the program exactly as given.
///
/// On macOS and Linux that is just the program. On Windows, `.cmd` and
/// `.bat` files (how npm installs `claude` and `codex`; `flutter.bat`,
/// `gradlew.bat`) always run through `cmd.exe`, which reads `&`, `|`, `>`
/// and `%` in their arguments as shell syntax. Passed naively, a prompt
/// such as `fix "this & del x` would run `del x`. So:
///
/// * an npm shim runs its JavaScript with `node` directly, no `cmd.exe`;
/// * any other batch file gets its command line escaped for `cmd.exe`
///   twice (once for `cmd /c`, once for the file's own `%*`), handed over
///   in [lineVariable] because `Process.start` would re-quote it. A line
///   break can't be passed this way, so it is refused.
class ProcessCommand {
  const ProcessCommand(
    this.executable,
    this.arguments, {
    this.environment = const {},
  });

  /// What to pass to `Process.start`.
  final String executable;
  final List<String> arguments;

  /// Variables the start needs on top of the caller's own; see
  /// [environmentFor].
  final Map<String, String> environment;

  /// Carries an escaped command line to `cmd.exe`.
  static const lineVariable = 'CODEFUSION_CMD_LINE';

  /// How to start the tool [name] (a command or a path) with [arguments].
  /// [name] is looked up like [PlatformEnv.resolveExecutable].
  ///
  /// Throws a [ProcessException] when an argument can't reach a batch file
  /// unchanged (a line break).
  static ProcessCommand resolve(
    String name,
    List<String> arguments, {
    PlatformEnv? platform,
    List<String> extraDirs = const [],
  }) {
    final env = platform ?? PlatformEnv.current;
    final executable = env.resolveExecutable(name, extraDirs: extraDirs);
    if (!env.isWindows) return ProcessCommand(executable, arguments);
    final ext = env.paths.extension(executable).toLowerCase();
    if (ext != '.cmd' && ext != '.bat') {
      return ProcessCommand(executable, arguments);
    }
    final node = _npmShim(executable, env);
    if (node != null) return ProcessCommand(node.$1, [node.$2, ...arguments]);
    for (final a in arguments) {
      if (a.contains('\n') || a.contains('\r')) {
        throw ProcessException(
          executable,
          arguments,
          'A line break cannot be passed to a .cmd or .bat file.',
        );
      }
    }
    final line = ['"$executable"', ...arguments.map(_escapeForBatch)];
    return ProcessCommand(
      env.env['ComSpec'] ?? env.env['COMSPEC'] ?? 'cmd.exe',
      ['/d', '/s', '/c', '%$lineVariable%'],
      environment: {lineVariable: line.join(' ')},
    );
  }

  /// The environment to start with: [base] plus [environment]. `null`
  /// (inherit everything) stays `null` when nothing needs adding.
  Map<String, String>? environmentFor(Map<String, String>? base) =>
      environment.isEmpty ? base : {...?base, ...environment};

  static final _shimScript = RegExp(r'"%~?dp0%?\\([^"]+)"\s+%\*');
  static final _cmdMeta = RegExp(r'[()%!^"<>&|;, ]');

  /// No character `cmd.exe` or a batch file's argument splitting treats
  /// specially (`=`, `,` and `;` separate batch arguments).
  static final _plain = RegExp(r'^[A-Za-z0-9_\-+./:@\\]+$');

  /// For an npm `cmd-shim` (`claude.cmd`): `node` and the script it runs,
  /// or `null` when [path] is some other batch file or no `node` is found.
  static (String, String)? _npmShim(String path, PlatformEnv env) {
    final String text;
    try {
      final file = File(path);
      if (file.lengthSync() > 16 * 1024) return null;
      text = file.readAsStringSync();
    } on FileSystemException {
      return null;
    }
    if (!text.toLowerCase().contains('node')) return null;
    final match = _shimScript.firstMatch(text);
    if (match == null) return null;
    final dir = env.paths.dirname(path);
    final script = env.paths.normalize(env.paths.join(dir, match.group(1)));
    if (!File(script).existsSync()) return null;
    final node = env.findIn('node.exe', [dir]) ?? env.findExecutable('node');
    return node == null ? null : (node, script);
  }

  /// [arg] quoted for the program's own parser (the C runtime's rules),
  /// then with every `cmd.exe` special character escaped with `^`, twice.
  ///
  /// A plain word (`run`, `--machine`, `C:\app\main.dart`) goes as it is,
  /// so a batch file that reads `%1` itself sees it unchanged; the escaping
  /// is exact only for `%*`, which passes it on to another program.
  static String _escapeForBatch(String arg) {
    if (_plain.hasMatch(arg)) return arg;
    var s = arg.replaceAllMapped(RegExp(r'(\\*)"'), (m) => '${m[1]}${m[1]}\\"');
    s = s.replaceAllMapped(RegExp(r'(\\*)$'), (m) => '${m[1]}${m[1]}');
    s = '"$s"';
    for (var i = 0; i < 2; i++) {
      s = s.replaceAllMapped(_cmdMeta, (m) => '^${m[0]}');
    }
    return s;
  }
}
