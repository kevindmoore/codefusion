/// A picked file is over the attachment size limit.
class AttachmentTooLarge implements Exception {
  AttachmentTooLarge(this.fileName, this.bytes, {required this.maxBytes});

  final String fileName;
  final int bytes;
  final int maxBytes;

  @override
  String toString() =>
      '$fileName is ${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB; '
      'attachments are limited to ${maxBytes ~/ (1024 * 1024)} MB';
}
