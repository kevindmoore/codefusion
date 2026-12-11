import 'dart:io';

import 'package:core/io.dart';
import 'package:path/path.dart' as p;

/// Starts a detached program; replaceable in tests.
typedef DetachedStarter = Future<void> Function(
  String executable,
  List<String> arguments,
  Map<String, String>? environment,
);

/// Opens a project file in the user's editor (IntelliJ IDEA, VS Code, an
/// application they picked) or shows it in Finder / File Explorer.
class ExternalToolService {
  ExternalToolService({PlatformCommands? platform, DetachedStarter? start})
    : _platform = platform ?? PlatformCommands.current,
      _start = start ?? _startDetached;

  final PlatformCommands _platform;
  final DetachedStarter _start;

  PlatformEnv get _env => _platform.env;

  static const supportedTools = {'idea', 'vscode', 'finder'};

  /// Prefix of a tool id naming an application the user picked, as
  /// `app:/Applications/Zed.app` or `app:C:\Program Files\Zed\zed.exe`.
  static const appPrefix = 'app:';

  /// Programs that run the file they are given as code. A picked
  /// "editor" must never be one, or opening a project file would run it.
  static const _interpreters = {
    'bash', 'cmd', 'cscript', 'mshta', 'node', 'perl', 'powershell', //
    'powershell_ise', 'pwsh', 'py', 'pythonw', 'python', 'python3',
    'regsvr32', 'rundll32', 'ruby', 'sh', 'wscript', 'wsl', 'dart',
  };

  /// The application an `app:` tool id names, or null when [toolId] is not
  /// one. Only an absolute, plain path to an installed application counts,
  /// so a client can never make the Host run an arbitrary program:
  ///
  /// * macOS: an existing `.app` bundle.
  /// * Windows: an existing `.exe` under Program Files or the per-user
  ///   `Programs` folder, and not a shell or script interpreter (which
  ///   would run the file instead of showing it).
  static String? applicationPath(String toolId, {PlatformEnv? env}) {
    final e = env ?? PlatformEnv.current;
    if (!toolId.startsWith(appPrefix)) return null;
    final path = toolId.substring(appPrefix.length);
    final paths = e.paths;
    if (!paths.isAbsolute(path) || paths.normalize(path) != path) return null;
    if (!e.isWindows) {
      if (paths.extension(path).toLowerCase() != '.app') return null;
      return Directory(path).existsSync() ? path : null;
    }
    if (paths.extension(path).toLowerCase() != '.exe') return null;
    final name = paths.basenameWithoutExtension(path).toLowerCase();
    if (_interpreters.contains(name)) return null;
    final roots = [
      e.env['ProgramFiles'],
      e.env['ProgramFiles(x86)'],
      e.env['ProgramW6432'],
      if (e.env['LOCALAPPDATA'] case final local?)
        paths.join(local, 'Programs'),
    ].whereType<String>().where((r) => r.isNotEmpty);
    final lower = path.toLowerCase();
    final inRoot = roots.any((r) => paths.isWithin(r.toLowerCase(), lower));
    if (!inRoot) return null;
    return File(path).existsSync() ? path : null;
  }

  /// IntelliJ IDEA's launcher: the JetBrains Toolbox script when there is
  /// one, else `idea` (Windows: `idea64.exe`) on `PATH`.
  String? resolveIntelliJPath() {
    final toolboxScripts = _env.isWindows
        ? _env.paths.join(
            _env.env['LOCALAPPDATA'] ?? '',
            'JetBrains',
            'Toolbox',
            'scripts',
          )
        : _env.inHome([
            'Library',
            'Application Support',
            'JetBrains',
            'Toolbox',
            'scripts',
          ]);
    return _env.findIn('idea', [toolboxScripts]) ??
        _env.findExecutable('idea') ??
        (_env.isWindows ? _env.findExecutable('idea64') : null);
  }

  Future<bool> open({
    required String toolId,
    required String targetPath,
    String? projectRoot,
    int? line,
    int? column,
  }) async {
    final resolvedTarget = projectRoot != null && !p.isAbsolute(targetPath)
        ? p.normalize(p.join(projectRoot, targetPath))
        : targetPath;

    // An application the user chose opens the file. Line numbers have no
    // common form across apps, so they are not passed.
    final app = applicationPath(toolId, env: _env);
    if (app != null) {
      final (exe, args) = _platform.openWithCommand(app, resolvedTarget);
      await _run(exe, args);
      return true;
    }

    switch (toolId) {
      case 'idea':
        await _run(resolveIntelliJPath() ?? 'idea', [
          if (line != null) ...['--line', '$line'],
          if (column != null) ...[
            '--column',
            '${(column - 1).clamp(0, 100000)}',
          ],
          resolvedTarget,
        ]);
        return true;

      case 'vscode':
        final targetWithLine = line != null
            ? '$resolvedTarget:$line'
            : resolvedTarget;
        await _run('code', ['--goto', targetWithLine]);
        return true;

      case 'finder':
        return _platform.reveal(resolvedTarget);

      default:
        // Never treat a client-supplied id as an executable name.
        throw ArgumentError.value(
          toolId,
          'toolId',
          'Unknown external tool (expected one of: $supportedTools, '
              'or $appPrefix followed by an installed application)',
        );
    }
  }

  /// Starts [name] detached; on Windows `code.cmd` and other batch
  /// launchers go through [ProcessCommand] so the file path reaches the
  /// editor unchanged.
  Future<void> _run(String name, List<String> args) async {
    final command = ProcessCommand.resolve(name, args, platform: _env);
    await _start(
      command.executable,
      command.arguments,
      command.environmentFor(null),
    );
  }

  static Future<void> _startDetached(
    String executable,
    List<String> arguments,
    Map<String, String>? environment,
  ) => Process.start(
    executable,
    arguments,
    environment: environment,
    runInShell: false,
    mode: ProcessStartMode.detached,
  );
}
