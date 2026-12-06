import 'dart:io';

import 'package:connectivity/src/secure/limited_socket.dart';
import 'package:connectivity/src/secure/websocket_frame_limiter.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Accepts a WebSocket upgrade on a `dart:io` [HttpRequest] with a frame
/// size limit enforced on the raw bytes (see [WebSocketFrameLimiter]), for
/// listeners reachable from other machines.
class LimitedWebSocketUpgrade {
  const LimitedWebSocketUpgrade._();

  /// Completes the upgrade and returns the channel, or answers a non-upgrade
  /// request with an error status and returns `null`. A client that sends a
  /// frame or message over [maxFrameBytes] has its socket destroyed.
  static Future<WebSocketChannel?> upgrade(
    HttpRequest request, {
    required int maxFrameBytes,
    Duration? pingInterval,
  }) async {
    final headers = request.headers;
    final key = headers.value('sec-websocket-key');
    final isUpgrade =
        request.method == 'GET' &&
        (headers.value('upgrade') ?? '').toLowerCase() == 'websocket' &&
        (headers.value('connection') ?? '').toLowerCase().contains('upgrade') &&
        headers.value('sec-websocket-version') == '13' &&
        key != null &&
        key.isNotEmpty &&
        key.length <= 64;
    if (!isUpgrade) {
      request.response.statusCode = HttpStatus.upgradeRequired;
      await request.response.close();
      return null;
    }
    request.response
      ..statusCode = HttpStatus.switchingProtocols
      ..headers.set(HttpHeaders.connectionHeader, 'Upgrade')
      ..headers.set(HttpHeaders.upgradeHeader, 'websocket')
      ..headers.set('Sec-WebSocket-Accept', WebSocketChannel.signKey(key));
    final socket = await request.response.detachSocket();
    final webSocket = WebSocket.fromUpgradedSocket(
      LimitedSocket(socket, maxFrameBytes: maxFrameBytes),
      serverSide: true,
    )..pingInterval = pingInterval;
    return IOWebSocketChannel(webSocket);
  }
}
