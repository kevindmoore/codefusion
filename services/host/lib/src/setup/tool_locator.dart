import 'dart:io';

/// Finds command-line tools the way the user's own terminal would.
///
/// A Host started outside a terminal (from the app or at login) gets a short
/// `PATH`, so `which claude` can miss a tool that is installed. The locator
/// searches, in order: the Host's `PATH`, the login shell's `PATH`, and the
/// folders common installers use. It never assumes a tool is in one of them.
class ToolLocator {
  ToolLocator({
    Map<String, String>? environment,
    Future<String?> Function()? loginShellPath,
    bool Function(String path)? isExecutable,
  }) : _env = environment ?? Platform.environment,
       _loginShellPath = loginShellPath ?? _readLoginShellPath,
       _isExecutable = isExecutable ?? _defaultIsExecutable;

  final Map<String, String> _env;
  final Future<String?> Function() _loginShellPath;
  final bool Function(String path) _isExecutable;
  List<String>? _dirs;

  /// Folders installers commonly use, relative to `HOME` when they start
  /// with `~`. Searched after both `PATH`s.
  static const commonDirs = [
    '~/.local/bin',
    '~/.npm-global/bin',
    '~/.bun/bin',
    '~/.opencode/bin',
    '~/.lmstudio/bin',
    '/opt/homebrew/bin',
    '/usr/local/bin',
    '/usr/bin',
    '/bin',
  ];

  /// The folders searched, in order, without duplicates.
  Future<List<String>> searchDirs() async {
    final cached = _dirs;
    if (cached != null) return cached;
    final home = _env['HOME'] ?? '';
    final seen = <String>{};
    final dirs = [
      ...?_env['PATH']?.split(':'),
      ...?(await _loginShellPath())?.split(':'),
      for (final d in commonDirs)
        d.startsWith('~/') ? '$home${d.substring(1)}' : d,
    ].where((d) => d.isNotEmpty && seen.add(d)).toList();
    return _dirs = dirs;
  }

  /// The full path of [name], or `null` if it isn't in any searched folder.
  Future<String?> find(String name) async {
    for (final dir in await searchDirs()) {
      final path = '$dir/$name';
      if (_isExecutable(path)) return path;
    }
    return null;
  }

  /// Forgets the searched folders, e.g. after an install changed them.
  void reset() => _dirs = null;

  static bool _defaultIsExecutable(String path) {
    final stat = File(path).statSync();
    if (stat.type == FileSystemEntityType.notFound ||
        stat.type == FileSystemEntityType.directory) {
      return false;
    }
    // Any execute bit (owner, group or other).
    return stat.mode & 0x49 != 0;
  }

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
