import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/log_redactor.dart';

/// Serves the tail of the Host's own log file to clients.
///
/// Clients (notably the sandboxed macOS desktop app) cannot read the Host's
/// data directory directly, so the Host reads the file and returns it over
/// the protocol.
class HostLogHandler {
  HostLogHandler({required this.logPath});

  final String? logPath;

  static const _maxTailBytes = 512 * 1024;

  Future<Map<String, Object?>> tail(Map<String, Object?> payload) async {
    final int maxLines = ((payload['maxLines'] as int?) ?? 400).clamp(1, 5000);
    final path = logPath;
    if (path == null || path.isEmpty) {
      return {'path': null, 'exists': false, 'lines': const <String>[]};
    }
    final file = File(path);
    if (!file.existsSync()) {
      return {'path': path, 'exists': false, 'lines': const <String>[]};
    }

    final raf = await file.open();
    try {
      final length = await raf.length();
      final start = length > _maxTailBytes ? length - _maxTailBytes : 0;
      await raf.setPosition(start);
      final bytes = await raf.read(length - start);
      var lines = const LineSplitter().convert(
        utf8.decode(bytes, allowMalformed: true),
      );
      // Drop a partial first line when we started mid-file.
      if (start > 0 && lines.isNotEmpty) lines = lines.sublist(1);
      if (lines.length > maxLines) {
        lines = lines.sublist(lines.length - maxLines);
      }
      return {
        'path': path,
        'exists': true,
        'lines': [for (final l in lines) LogRedactor.redact(l)],
      };
    } finally {
      await raf.close();
    }
  }
}
