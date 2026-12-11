import 'dart:io';

/// The permission code compares paths as `/`-separated text, the way Claude
/// Code's rules write them. On Windows, paths arrive as `C:\proj\a.dart`
/// (file tools, the Host's project folder) or `/tmp/x` (Git Bash); this
/// puts both in one form: `C:/proj/a.dart`, `/tmp/x`.
///
/// On macOS and Linux a backslash is an ordinary file-name character, so
/// nothing is rewritten there.
class PermissionPath {
  const PermissionPath._();

  /// Whether paths follow Windows rules. Tests may flip it.
  static bool windows = Platform.isWindows;

  static final _drive = RegExp(r'^[A-Za-z]:/');

  /// [path] with `\` turned into `/` on Windows.
  static String slashes(String path) =>
      windows ? path.replaceAll(r'\', '/') : path;

  /// Whether the `/`-separated [path] is absolute: `/x`, or `C:/x` on
  /// Windows.
  static bool isAbsolute(String path) =>
      path.startsWith('/') || (windows && _drive.hasMatch(path));

  /// The drive prefix of [path] (`C:`), or an empty string.
  static String drive(String path) =>
      windows && _drive.hasMatch(path) ? path.substring(0, 2) : '';

  /// Whether file names compare without regard to case (Windows).
  static bool get caseInsensitive => windows;
}
