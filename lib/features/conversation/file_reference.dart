import 'package:core/core.dart';

/// A file path mentioned in chat text, split from any `:line[:column]`
/// suffix. Used to decide which inline code spans name a file, and what the
/// copy button next to a file link puts on the clipboard.
class FileReference {
  const FileReference(this.path, {this.line});

  /// The complete path as written, without the line suffix.
  final String path;
  final int? line;

  /// Tooltip shared by every "copy this file path" button.
  static const copyTooltip = 'Copy file path';

  static final _whitespace = RegExp(r'\s');
  static final _lineSuffix = RegExp(r':(\d+)(?:[:-]\d+)?$');
  static final _extension = RegExp(r'\.([A-Za-z][A-Za-z0-9]{0,11})$');
  static final _dotfile = RegExp(r'^\.[A-Za-z][\w.-]*$');

  /// Extensions that mark a bare name (no directory) as a file. Names with a
  /// directory (`a/b.x`) count as files whatever their extension, so this
  /// list only has to keep `widget.text` or `Clipboard.setData` out.
  static const knownExtensions = {
    'arb', 'bat', 'c', 'cc', 'cfg', 'conf', 'cpp', 'cs', 'css', 'csv', //
    'dart', 'diff', 'entitlements', 'env', 'gif', 'go', 'gradle', 'h', //
    'hpp', 'html', 'ini', 'java', 'jpeg', 'jpg', 'js', 'json', 'jsx', //
    'kt', 'kts', 'lock', 'log', 'm', 'md', 'mjs', 'mm', 'patch', 'pdf', //
    'php', 'plist', 'png', 'properties', 'proto', 'ps1', 'py', 'rb', 'rs', //
    'scss', 'sh', 'sql', 'svg', 'swift', 'toml', 'ts', 'tsx', 'txt', //
    'xcconfig', 'xml', 'yaml', 'yml', 'zsh',
  };

  /// Parses [text] (for example an inline code span) as a file reference.
  /// Returns null for anything that does not look like a file: commands
  /// with spaces, URLs, directories, or `object.member` code.
  static FileReference? tryParse(String text) {
    final token = text.trim();
    if (token.isEmpty || _whitespace.hasMatch(token)) return null;
    if (token.contains('://')) return null;
    final suffix = _lineSuffix.firstMatch(token);
    final path = suffix == null ? token : token.substring(0, suffix.start);
    final line = suffix == null ? null : int.tryParse(suffix.group(1)!);
    final name = FileNames.of(path);
    if (name.isEmpty) return null;
    // Dotfiles such as `.gitignore` or `.env`.
    if (_dotfile.hasMatch(name) && !name.substring(1).contains('.')) {
      return FileReference(path, line: line);
    }
    final extension = _extension.firstMatch(name);
    if (extension == null) return null;
    final hasDirectory = path.contains('/');
    final known = knownExtensions.contains(extension.group(1)!.toLowerCase());
    return hasDirectory || known ? FileReference(path, line: line) : null;
  }
}
