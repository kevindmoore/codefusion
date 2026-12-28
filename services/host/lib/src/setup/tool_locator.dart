import 'dart:io';

import 'package:core/io.dart';

/// Finds command-line tools the way the user's own terminal would.
///
/// A Host started outside a terminal (from the app or at login) gets a short
/// `PATH`, so `which claude` can miss a tool that is installed. The locator
/// searches, in order: the Host's `PATH`, the login shell's `PATH`, and the
/// folders common installers use. It never assumes a tool is in one of them.
///
/// On Windows there is no login shell; the registry's current `PATH` takes
/// its place, because the Host's own `PATH` is whatever its starter had,
/// which can predate a tool's install. `PATHEXT` decides what runs
/// (`claude.cmd`).
class ToolLocator {
  ToolLocator({
    Map<String, String>? environment,
    Future<String?> Function()? loginShellPath,
    bool Function(String path)? isExecutable,
    bool? isWindows,
  }) : _platform = PlatformEnv(
         environment: environment,
         isWindows: isWindows,
         isExecutableFile: isExecutable,
       ),
       _loginShellPath =
           loginShellPath ??
           ((isWindows ?? Platform.isWindows)
               ? (() => WindowsCommands().registryPath())
               : _readLoginShellPath);

  final PlatformEnv _platform;
  final Future<String?> Function() _loginShellPath;
  List<String>? _dirs;

  /// Folders installers commonly use on macOS and Linux, relative to `HOME`
  /// when they start with `~`. Searched after both `PATH`s.
  static const commonDirs = [
    '~/.local/bin',
    '~/.npm-global/bin',
    '~/.bun/bin',
    '~/.opencode/bin',
    '~/.grok/bin',
    '~/.lmstudio/bin',
    '/opt/homebrew/bin',
    '/usr/local/bin',
    '/usr/bin',
    '/bin',
  ];

  /// The Windows equivalents: npm's global folder, the per-user installer
  /// folders, winget's links and Git for Windows.
  List<String> _windowsCommonDirs() {
    final env = _platform.env;
    final w = _platform.paths;
    final home = _platform.home;
    final appData = env['APPDATA'] ?? '';
    final local = env['LOCALAPPDATA'] ?? '';
    final programFiles = env['ProgramFiles'] ?? r'C:\Program Files';
    final programFilesX86 =
        env['ProgramFiles(x86)'] ?? r'C:\Program Files (x86)';
    return [
      if (appData.isNotEmpty) w.join(appData, 'npm'),
      if (home.isNotEmpty) ...[
        w.join(home, '.local', 'bin'),
        w.join(home, '.bun', 'bin'),
        w.join(home, '.grok', 'bin'),
        w.join(home, '.lmstudio', 'bin'),
      ],
      if (local.isNotEmpty) ...[
        w.join(local, 'Microsoft', 'WinGet', 'Links'),
        // Codex's own installer.
        w.join(local, 'Programs', 'OpenAI', 'Codex', 'bin'),
        w.join(local, 'Programs', 'Git', 'cmd'),
      ],
      w.join(programFiles, 'Git', 'cmd'),
      w.join(programFiles, 'nodejs'),
      // Cloudflare's MSI (and winget's Cloudflare.cloudflared).
      w.join(programFilesX86, 'cloudflared'),
      w.join(programFiles, 'cloudflared'),
    ];
  }

  /// The folders searched, in order, without duplicates.
  Future<List<String>> searchDirs() async {
    final cached = _dirs;
    if (cached != null) return cached;
    final home = _platform.home;
    final seen = <String>{};
    final dirs = [
      ..._platform.pathDirs,
      ..._platform.splitPathList(await _loginShellPath()),
      if (_platform.isWindows)
        ..._windowsCommonDirs()
      else
        for (final d in commonDirs)
          d.startsWith('~/') ? '$home${d.substring(1)}' : d,
    ].where((d) => d.isNotEmpty && seen.add(d)).toList();
    return _dirs = dirs;
  }

  /// The full path of [name], or `null` if it isn't in any searched folder.
  /// On Windows this also finds `name.cmd`, `name.exe` and so on.
  Future<String?> find(String name) async =>
      _platform.findIn(name, await searchDirs());

  /// Forgets the searched folders, e.g. after an install changed them.
  void reset() => _dirs = null;

  /// Asks the user's login shell for its `PATH`. Best effort: a slow or
  /// broken shell profile just means fewer folders are searched.
  static Future<String?> _readLoginShellPath() async {
    final shell = Platform.environment['SHELL'];
    if (shell == null || shell.isEmpty || !File(shell).existsSync()) {
      return null;
    }
    try {
      final res = await Process.run(shell, [
        '-lc',
        r'printf "%s" "$PATH"',
      ], runInShell: false).timeout(const Duration(seconds: 5));
      if (res.exitCode != 0) return null;
      final out = (res.stdout as String).trim();
      // Profiles can print banners; the PATH is the last line.
      return out.split('\n').last;
    } on Object {
      return null;
    }
  }
}
