import 'dart:async';
import 'dart:convert';

import 'package:connectivity/connectivity.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Opens the WebSocket a [HostClient] talks over.
///
/// With a [hostKey] (from the Host's QR code) the connection is end-to-end
/// encrypted to that key, so a `ws://` address on a shared Wi-Fi network or
/// a relay in the middle sees only ciphertext. Without one, the address
/// itself must be safe: `wss://`, or `ws://` to this machine.
class HostChannelOpener {
  const HostChannelOpener._();

  /// The Host's 32-byte public key from its base64url text form.
  static List<int> decodeHostKey(String text) {
    final bytes = base64Url.decode(base64Url.normalize(text.trim()));
    if (bytes.length != 32) {
      throw const FormatException('Host key must be 32 bytes');
    }
    return bytes;
  }

  /// [timeout] bounds connecting (and the handshake, when encrypted). A
  /// plain connection with no [timeout] waits as long as the system does.
  static Future<WebSocketChannel> open(
    Uri target, {
    required bool Function(Uri) isSecureTransport,
    String? hostKey,
    Duration? timeout,
  }) async {
    final key = hostKey == null ? null : decodeHostKey(hostKey);
    if (key == null && !isSecureTransport(target)) {
      throw StateError(
        'Refusing unencrypted connection to $target. '
        'Remote Hosts must use wss:// (TLS).',
      );
    }
    final raw = WebSocketChannel.connect(target);
    if (key != null) {
      return SecureWebSocketChannel.initiate(
        raw,
        hostPublicKey: key,
        timeout: timeout ?? const Duration(seconds: 15),
      );
    }
    try {
      await (timeout == null ? raw.ready : raw.ready.timeout(timeout));
    } catch (_) {
      unawaited(raw.sink.close());
      rethrow;
    }
    return raw;
  }
}
