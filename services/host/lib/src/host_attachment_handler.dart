import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Saves files a phone attaches to a message onto the Host, so the agent can
/// read them. A phone's own file paths mean nothing on this machine.
///
/// Files go to `<dir>/<conversation>/<time>/<name>`; names are reduced to a
/// safe base name, so a client can't write anywhere else.
class HostAttachmentHandler {
  HostAttachmentHandler({
    Directory? dir,
    this.maxBytes = defaultMaxBytes,
    this.conversationExists,
  }) : dir =
           dir ??
           Directory(
             p.join(Directory.systemTemp.path, 'codefusion-attachments'),
           );

  /// 10 MB: screenshots and logs fit; the base64 payload (about 13.4 MB)
  /// stays well under the secure connection's 32 MB message limit.
  static const defaultMaxBytes = 10 * 1024 * 1024;

  final Directory dir;
  final int maxBytes;

  /// Whether a conversation with this id exists; uploads for any other id
  /// are refused. `null` skips the check (tests).
  final Future<bool> Function(String conversationId)? conversationExists;

  static final _unsafe = RegExp(r'[^A-Za-z0-9._-]');

  Future<Map<String, Object?>> upload(Map<String, Object?> payload) async {
    final rawId = payload['conversationId'] as String? ?? '';
    final conversationId = _safe(rawId);
    final fileName = _safe(p.basename(payload['fileName'] as String? ?? ''));
    final data = payload['dataBase64'];
    // `.` and `..` survive [_safe] and would name this folder or its parent.
    if (conversationId.isEmpty || RegExp(r'^\.+$').hasMatch(conversationId)) {
      throw ArgumentError('attachment.upload needs a conversationId');
    }
    final exists = conversationExists;
    if (exists != null && !await exists(rawId)) {
      throw ArgumentError('attachment.upload: unknown conversation');
    }
    if (data is! String) {
      throw ArgumentError('attachment.upload needs dataBase64');
    }
    // Checked before decoding, so an oversized upload is never held twice.
    if (data.length > (maxBytes + 2) ~/ 3 * 4) {
      throw ArgumentError(_tooLarge);
    }
    final List<int> bytes;
    try {
      bytes = base64Decode(data);
    } on FormatException {
      throw ArgumentError('attachment.upload: dataBase64 is not valid base64');
    }
    if (bytes.length > maxBytes) throw ArgumentError(_tooLarge);

    // One folder per upload keeps the original name (the app shows it) while
    // two uploads of "image.jpg" can't overwrite each other.
    final folder = Directory(
      p.join(
        dir.path,
        conversationId,
        '${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    await folder.create(recursive: true);
    final name = fileName.isEmpty || fileName.startsWith('.')
        ? 'attachment$fileName'
        : fileName;
    final file = File(p.join(folder.path, name));
    await file.writeAsBytes(bytes, flush: true);
    return {'path': file.path};
  }

  String get _tooLarge =>
      'File is larger than ${maxBytes ~/ (1024 * 1024)} MB, the attachment limit';

  /// Keeps letters, digits, `.`, `_` and `-`, so separators can't survive;
  /// a result made only of dots is refused by the caller.
  static String _safe(String s) => s.replaceAll(_unsafe, '_');
}
