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
    this.maxTotalBytes = defaultMaxTotalBytes,
    this.conversationExists,
  }) : dir =
           dir ??
           Directory(
             p.join(Directory.systemTemp.path, 'codefusion-attachments'),
           );

  /// 10 MB: screenshots and logs fit; the base64 payload (about 13.4 MB)
  /// stays well under the secure connection's 32 MB message limit.
  static const defaultMaxBytes = 10 * 1024 * 1024;

  /// Uploads older than this are removed when the Host starts.
  static const defaultMaxAge = Duration(days: 30);

  /// The most the attachments folder keeps; the oldest uploads go first.
  static const defaultMaxTotalBytes = 500 * 1024 * 1024;

  final Directory dir;
  final int maxBytes;
  final int maxTotalBytes;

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
    // Keeps the folder under its size cap; the new upload is the newest, so
    // it is the last to go.
    await prune(maxAge: null);
    return {'path': file.path};
  }

  /// Deletes every file attached in [conversationId], once the conversation
  /// itself is deleted.
  Future<void> deleteConversation(String conversationId) async {
    final safe = _safe(conversationId);
    if (safe.isEmpty || RegExp(r'^\.+$').hasMatch(safe)) return;
    final folder = Directory(p.join(dir.path, safe));
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  /// Removes uploads older than [maxAge] (when given), then the oldest
  /// uploads until the folder holds at most [maxTotalBytes]. Run when the
  /// Host starts and after each upload. Errors are left to the caller.
  Future<void> prune({Duration? maxAge = defaultMaxAge, DateTime? now}) async {
    if (!await dir.exists()) return;
    final uploads = <({Directory folder, DateTime time, int bytes})>[];
    await for (final conv in dir.list(followLinks: false)) {
      if (conv is! Directory) continue;
      await for (final upload in conv.list(followLinks: false)) {
        if (upload is! Directory) continue;
        uploads.add((
          folder: upload,
          time: await _uploadTime(upload),
          bytes: await _size(upload),
        ));
      }
    }
    uploads.sort((a, b) => a.time.compareTo(b.time));
    final cutoff = maxAge == null
        ? null
        : (now ?? DateTime.now()).subtract(maxAge);
    var total = uploads.fold<int>(0, (sum, u) => sum + u.bytes);
    for (final u in uploads) {
      final expired = cutoff != null && u.time.isBefore(cutoff);
      if (!expired && total <= maxTotalBytes) continue;
      await u.folder.delete(recursive: true);
      total -= u.bytes;
    }
    // Conversation folders left empty. Only on the full sweep at start: an
    // upload running beside this one may have just made its folder.
    if (maxAge == null) return;
    await for (final conv in dir.list(followLinks: false)) {
      if (conv is Directory && await conv.list().isEmpty) {
        await conv.delete();
      }
    }
  }

  /// When an upload was saved: its folder is named after the time.
  static Future<DateTime> _uploadTime(Directory folder) async {
    final micros = int.tryParse(p.basename(folder.path));
    if (micros != null) {
      return DateTime.fromMicrosecondsSinceEpoch(micros);
    }
    return (await folder.stat()).modified;
  }

  static Future<int> _size(Directory folder) async {
    var bytes = 0;
    await for (final f in folder.list(recursive: true, followLinks: false)) {
      if (f is File) bytes += await f.length();
    }
    return bytes;
  }

  String get _tooLarge =>
      'File is larger than ${maxBytes ~/ (1024 * 1024)} MB, the attachment limit';

  /// Keeps letters, digits, `.`, `_` and `-`, so separators can't survive;
  /// a result made only of dots is refused by the caller.
  static String _safe(String s) => s.replaceAll(_unsafe, '_');
}
