/// The last part of a file path, whichever machine the path came from.
///
/// Paths reach the app from the Host and from AI tools on any platform:
/// `/Users/me/a.dart`, `C:\proj\a.dart`, or `C:/proj/a.dart`. The local
/// platform's separator says nothing about them, so both `/` and `\` count.
/// Git paths always use `/` and work too.
class FileNames {
  const FileNames._();

  static final _separator = RegExp(r'[/\\]');

  /// `a.dart` for `/p/a.dart`, `C:\p\a.dart` or `a.dart`; empty when the
  /// path ends in a separator (a folder).
  static String of(String path) =>
      path.substring(path.lastIndexOf(_separator) + 1);

  /// Whether the Files panel leaves out an entry named [name]. It shows the
  /// folder as it is on disk, including dot files (`.github`, `.gitignore`)
  /// and build output; only git's own data and Finder's clutter are left
  /// out.
  static bool hiddenInBrowser(String name) =>
      name == '.git' || name == '.DS_Store';
}
