import 'dart:convert';
import 'dart:io';

/// Reads both sides of a changed image so the Diff panel can show pictures
/// instead of a text diff git can't make.
///
/// "Before" is the side the text diff compares against for the same mode:
/// the baseline commit normally, `HEAD` for `staged`, and the index for
/// `unstaged`. "After" is the index for `staged`, else the working file.
class GitImageReader {
  const GitImageReader();

  /// Larger images are not sent; the panel says so instead.
  static const maxBytes = 15 * 1024 * 1024;

  /// `{before, after}` as base64 (null when that side has no file, e.g. a
  /// new or deleted image) and `tooLarge` when a side was skipped for size.
  Future<Map<String, Object?>> read({
    required String executionDir,
    required String baseSha,
    required String relativePath,
    String? mode,
  }) async {
    var tooLarge = false;
    String? encode(List<int>? bytes) {
      if (bytes == null) return null;
      if (bytes.length > maxBytes) {
        tooLarge = true;
        return null;
      }
      return base64Encode(bytes);
    }

    final beforeSpec = switch (mode) {
      'staged' => 'HEAD:$relativePath',
      'unstaged' => ':$relativePath',
      _ => '$baseSha:$relativePath',
    };
    final before = await _show(executionDir, beforeSpec);
    final after = mode == 'staged'
        ? await _show(executionDir, ':$relativePath')
        : await _readWorking(executionDir, relativePath);
    return {
      'before': encode(before),
      'after': encode(after),
      'tooLarge': tooLarge,
    };
  }

  Future<List<int>?> _show(String dir, String spec) async {
    final res = await Process.run(
      'git',
      ['show', spec],
      workingDirectory: dir,
      stdoutEncoding: null,
      runInShell: false,
    );
    if (res.exitCode != 0) return null;
    return res.stdout as List<int>;
  }

  Future<List<int>?> _readWorking(String dir, String relativePath) async {
    final file = File('$dir/$relativePath');
    if (!file.existsSync()) return null;
    return file.readAsBytes();
  }
}
