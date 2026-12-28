import 'dart:io';

import 'package:path/path.dart' as p;

/// Facts about the machine that differ between macOS/Linux and Windows: the
/// home folder, CodeFusion's data folder, `PATH`, and how to find a
/// command-line tool. Everything that needs one of these goes through here
/// instead of reading `HOME` or running `which`.
///
/// [environment] and [isWindows] default to the real process; tests pass
/// their own.
class PlatformEnv {
  PlatformEnv({
    Map<String, String>? environment,
    bool? isWindows,
    this._isExecutableFile,
  }) : env = environment ?? Platform.environment,
       isWindows = isWindows ?? Platform.isWindows;

  /// This process's environment.
  static final current = PlatformEnv();

  final Map<String, String> env;
  final bool isWindows;
  final bool Function(String path)? _isExecutableFile;

  /// Path rules for this platform (separator, joining, absolute paths).
  p.Context get paths => isWindows ? p.windows : p.posix;

  /// The user's home folder, or '' if the environment doesn't say.
  ///
  /// Windows: `USERPROFILE`. `HOME` is ignored there, because Git Bash sets
  /// it to a Unix-style path (`/c/Users/...`) that Windows programs can't
  /// open.
  String get home {
    if (isWindows) {
      final profile = env['USERPROFILE'];
      if (profile != null && profile.isNotEmpty) return profile;
      final drive = env['HOMEDRIVE'], path = env['HOMEPATH'];
      if (drive != null && path != null) return '$drive$path';
      return '';
    }
    return env['HOME'] ?? '';
  }

  /// [segments] joined under [home], e.g. `inHome(['.claude', 'settings.json'])`.
  String inHome(List<String> segments) =>
      paths.joinAll([home.isEmpty ? '.' : home, ...segments]);

  /// Per-user folders the AI tools' own installers put them in, searched
  /// after `PATH`: an install may not add its folder to `PATH`, and a
  /// running Host keeps the `PATH` it started with.
  List<String> get toolInstallDirs {
    final local = env['LOCALAPPDATA'] ?? '';
    final appData = env['APPDATA'] ?? '';
    return [
      inHome(['.local', 'bin']),
      inHome(['.grok', 'bin']),
      if (isWindows) ...[
        if (local.isNotEmpty)
          paths.join(local, 'Programs', 'OpenAI', 'Codex', 'bin'),
        if (appData.isNotEmpty) paths.join(appData, 'npm'),
      ] else ...[
        inHome(['.npm-global', 'bin']),
        inHome(['.opencode', 'bin']),
        '/opt/homebrew/bin',
        '/usr/local/bin',
      ],
    ];
  }

  /// Where CodeFusion keeps its data (`~/.codefusion`), unless
  /// `CODEFUSION_DATA_DIR` names another folder (a second, test Host).
  String get dataDir {
    final override = env['CODEFUSION_DATA_DIR'];
    if (override != null && override.isNotEmpty) return override;
    return inHome(['.codefusion']);
  }

  /// The separator between `PATH` entries.
  String get pathListSeparator => isWindows ? ';' : ':';

  /// The `PATH` folders, in order, without empty entries.
  List<String> get pathDirs => splitPathList(env['PATH'] ?? env['Path']);

  /// Splits a `PATH`-style list.
  List<String> splitPathList(String? value) => [
    for (final d in (value ?? '').split(pathListSeparator))
      if (d.trim().isNotEmpty) d.trim(),
  ];

  /// File extensions Windows runs without being typed (`PATHEXT`), lower
  /// case. Empty elsewhere.
  List<String> get executableExtensions {
    if (!isWindows) return const [];
    final raw = env['PATHEXT'] ?? '.COM;.EXE;.BAT;.CMD';
    return [
      for (final e in raw.split(';'))
        if (e.trim().isNotEmpty) e.trim().toLowerCase(),
    ];
  }

  /// Whether [name] already names a file rather than a command to look up.
  bool isPath(String name) =>
      name.contains('/') || (isWindows && name.contains(r'\'));

  /// The full path of the tool [name], searching [extraDirs] after `PATH`;
  /// `null` if it isn't found. On Windows this also finds `name.cmd`,
  /// `name.exe` and the other `PATHEXT` forms; npm installs tools as
  /// `.cmd` files, which `Process.start('name')` alone would not find.
  String? findExecutable(String name, {List<String> extraDirs = const []}) =>
      findIn(name, [...pathDirs, ...extraDirs]);

  /// Like [findExecutable], but searches only [dirs].
  String? findIn(String name, Iterable<String> dirs) {
    if (isPath(name)) return _candidates(name).where(_isExecutable).firstOrNull;
    final seen = <String>{};
    for (final dir in dirs) {
      if (!seen.add(dir)) continue;
      for (final candidate in _candidates(paths.join(dir, name))) {
        if (_isExecutable(candidate)) return candidate;
      }
    }
    return null;
  }

  /// [name] as a path [Process.start] can run: the found file, or [name]
  /// unchanged when it isn't found (so the start fails with the usual
  /// "not found" error).
  String resolveExecutable(String name, {List<String> extraDirs = const []}) =>
      findExecutable(name, extraDirs: extraDirs) ?? name;

  Iterable<String> _candidates(String path) sync* {
    if (!isWindows) {
      yield path;
      return;
    }
    final ext = paths.extension(path).toLowerCase();
    if (ext.isNotEmpty && executableExtensions.contains(ext)) {
      yield path;
      return;
    }
    for (final e in executableExtensions) {
      yield '$path$e';
    }
  }

  bool _isExecutable(String path) {
    final check = _isExecutableFile;
    if (check != null) return check(path);
    final stat = File(path).statSync();
    if (stat.type != FileSystemEntityType.file &&
        stat.type != FileSystemEntityType.link) {
      // An app execution alias (`winget.exe` in
      // %LOCALAPPDATA%\Microsoft\WindowsApps) is a link whose target this
      // process may not read, so following it finds nothing; it still runs.
      return isWindows &&
          FileSystemEntity.typeSync(path, followLinks: false) ==
              FileSystemEntityType.link;
    }
    // Windows has no execute bit: the extension decides (see _candidates).
    return isWindows || stat.mode & 0x49 != 0;
  }
}
