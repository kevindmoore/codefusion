import 'package:codefusion/features/conversation/attachment_too_large.dart';
import 'package:core/core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

export 'attachment_too_large.dart';

/// Sends a picked file's bytes to the Host and returns its path there.
typedef UploadAttachment = Future<String> Function({
  required String conversationId,
  required String fileName,
  required List<int> bytes,
});

/// Turns a picked file into a path the agent on the Host can open.
///
/// An app on the Host's own machine (connected over loopback) can hand over
/// its paths as they are. Anywhere else the paths don't exist on the Host:
/// a phone's (`/data/user/0/...`), or a desktop app connected to a Host on
/// another Mac. Then the file is uploaded and the Host's copy is used.
class AttachmentResolver {
  AttachmentResolver({required this.upload, this._uploadFiles, this.hostUri});

  final UploadAttachment upload;

  /// Forces uploading on or off; null decides from the platform and
  /// [hostUri].
  final bool? _uploadFiles;

  /// The address the Host is reached at right now.
  final Uri? Function()? hostUri;

  /// Same limit as the Host's (`HostAttachmentHandler.defaultMaxBytes`),
  /// checked here so a large file is refused before it's read into memory.
  static const maxBytes = 10 * 1024 * 1024;

  bool get uploadFiles {
    final forced = _uploadFiles;
    if (forced != null) return forced;
    if (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS) {
      return true;
    }
    final target = hostUri?.call();
    return target != null && !isLoopback(target);
  }

  /// True when [target] is this machine.
  static bool isLoopback(Uri target) {
    final host = target.host.toLowerCase();
    return host == 'localhost' ||
        host == '::1' ||
        host == '[::1]' ||
        RegExp(r'^127(\.\d{1,3}){3}$').hasMatch(host);
  }

  Future<String> hostPath(XFile file, {required String conversationId}) async {
    if (!uploadFiles) return file.path;
    final size = await file.length();
    if (size > maxBytes) {
      throw AttachmentTooLarge(
        FileNames.of(file.name),
        size,
        maxBytes: maxBytes,
      );
    }
    final Uint8List bytes = await file.readAsBytes();
    return upload(
      conversationId: conversationId,
      fileName: FileNames.of(file.name),
      bytes: bytes,
    );
  }
}
