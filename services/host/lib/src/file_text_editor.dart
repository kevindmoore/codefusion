import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Reads and saves text files for the in-app editor.
///
/// - Line endings are kept: a CRLF file is edited with `\n` and saved back
///   with `\r\n`.
/// - A save is refused when the file changed on disk since it was read
///   (an agent may be editing it too), unless the user chooses to overwrite.
/// - Large or binary files are refused rather than mangled.
/// - Writes go to a temporary file first, then replace the original, so a
///   failed save never leaves half a file.
class FileTextEditor {
  const FileTextEditor._();

  /// Larger files are better edited in a real editor.
  static const maxBytes = 2 * 1024 * 1024;

  static int _modified(File f) => f.lastModifiedSync().millisecondsSinceEpoch;

  /// `{content, modifiedMs, crlf}`, or `{error}` when it cannot be edited.
  static Future<Map<String, Object?>> read(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      return {'error': 'The file no longer exists.'};
    }
    final length = await file.length();
    if (length > maxBytes) {
      return {
        'error':
            'The file is ${(length / 1024 / 1024).toStringAsFixed(1)} MB, '
            'too large to edit here.',
      };
    }
    final bytes = await file.readAsBytes();
    if (bytes.contains(0)) {
      return {
        'error': 'This looks like a binary file, so it cannot be edited.',
      };
    }
    final String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      return {'error': 'The file is not UTF-8 text, so it cannot be edited.'};
    }
    final crlf = text.contains('\r\n');
    return {
      'content': crlf ? text.replaceAll('\r\n', '\n') : text,
      'modifiedMs': _modified(file),
      'crlf': crlf,
    };
  }

  /// `{saved: true, modifiedMs}`, or `{saved: false, conflict: true,
  /// modifiedMs}` when the file changed after [expectedModifiedMs] and
  /// [force] is false.
  static Future<Map<String, Object?>> write(
    String path,
    String content, {
    int? expectedModifiedMs,
    bool crlf = false,
    bool force = false,
  }) async {
    if (p.split(path).contains('.git')) {
      throw StateError('Files inside .git cannot be edited.');
    }
    // Save through a symlink to the real file instead of replacing the link.
    if (await FileSystemEntity.isLink(path)) {
      path = await File(path).resolveSymbolicLinks();
    }
    final file = File(path);
    if (!force && expectedModifiedMs != null && await file.exists()) {
      final now = _modified(file);
      if (now != expectedModifiedMs) {
        return {'saved': false, 'conflict': true, 'modifiedMs': now};
      }
    }
    final text = crlf
        ? content.replaceAll('\r\n', '\n').replaceAll('\n', '\r\n')
        : content;
    final temp = File(
      p.join(
        p.dirname(path),
        '.${p.basename(path)}.codefusion-${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    try {
      await temp.writeAsString(text, flush: true);
      // Keep the original's permissions (an executable script stays one).
      if (await file.exists() && !Platform.isWindows) {
        final mode = (await file.stat()).mode & 0x1FF;
        await Process.run('chmod', [mode.toRadixString(8), temp.path]);
      }
      await temp.rename(path);
    } catch (_) {
      if (await temp.exists()) await temp.delete();
      rethrow;
    }
    return {'saved': true, 'modifiedMs': _modified(file)};
  }
}
