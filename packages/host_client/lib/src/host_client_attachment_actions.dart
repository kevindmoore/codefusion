import 'dart:convert';

import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

extension HostClientAttachmentActions on HostClient {
  /// Copies [bytes] onto the Host and returns the file's path there, for
  /// clients (phones) whose own file paths the Host can't open.
  Future<String> uploadAttachment({
    required String conversationId,
    required String fileName,
    required List<int> bytes,
  }) async {
    final res = await request(HostMethods.attachmentUpload, {
      'conversationId': conversationId,
      'fileName': fileName,
      'dataBase64': base64Encode(bytes),
    });
    final path = res['path'];
    if (path is! String || path.isEmpty) {
      throw StateError('The Host did not return a path for $fileName');
    }
    return path;
  }
}
