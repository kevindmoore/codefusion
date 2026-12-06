import 'dart:io';

import 'package:codefusion_host/src/log_redactor.dart';

/// Appends timestamped, redacted lines to the Host's log file
/// (`~/.codefusion/host.log`), so errors survive app and Host restarts.
///
/// Writes are synchronous appends: each call is one short line, errors are
/// rare, and a crash right after an error must not lose it. [rotateIfLarge]
/// keeps the file bounded across restarts. Logging never throws; a failure
/// to write is reported on stderr once.
class HostLog {
  HostLog(String? path, {this.maxBytes = 5 * 1024 * 1024})
    : _file = (path == null || path.isEmpty) ? null : File(path);

  /// A log that writes nowhere (tests, or no log path configured).
  HostLog.none() : _file = null, maxBytes = 0;

  final File? _file;
  final int maxBytes;
  bool _warned = false;

  String? get path => _file?.path;

  void info(String source, String message) => _write('INFO', source, message);

  void warn(String source, String message) => _write('WARN', source, message);

  /// Records an error with its context. [stack] is kept to its first lines.
  void error(
    String source,
    String message, {
    String? conversationId,
    Object? error,
    StackTrace? stack,
  }) {
    final b = StringBuffer(message);
    if (conversationId != null) b.write(' [conversation $conversationId]');
    if (error != null) b.write(': $error');
    if (stack != null) {
      final frames = stack.toString().trim().split('\n').take(8);
      for (final f in frames) {
        b.write('\n    $f');
      }
    }
    _write('ERROR', source, b.toString());
  }

  void _write(String level, String source, String message) {
    final f = _file;
    if (f == null) return;
    final ts = DateTime.now().toUtc().toIso8601String();
    final text = LogRedactor.redact(message.replaceAll('\r', ''));
    try {
      _secure(f);
      f.writeAsStringSync(
        '$ts $level [$source] $text\n',
        mode: FileMode.append,
        flush: true,
      );
    } catch (e) {
      if (!_warned) {
        _warned = true;
        stderr.writeln('CodeFusion: cannot write ${f.path}: $e');
      }
    }
  }

  bool _secured = false;

  /// Makes the log owner-only (0600) before the first line is written: it
  /// holds commands, paths and error text that redaction may not catch.
  void _secure(File f) {
    if (_secured) return;
    _secured = true;
    if (!f.existsSync()) f.createSync(recursive: true);
    if (!Platform.isWindows) {
      Process.runSync('chmod', ['600', f.path], runInShell: false);
    }
  }

  /// Moves a log past [maxBytes] to `<path>.1`. Call once at Host start,
  /// before anything (including a launcher's output redirect) writes to it.
  void rotateIfLarge() {
    final f = _file;
    try {
      if (f == null || maxBytes <= 0 || !f.existsSync()) return;
      if (f.lengthSync() >= maxBytes) f.renameSync('${f.path}.1');
    } catch (_) {}
  }
}
