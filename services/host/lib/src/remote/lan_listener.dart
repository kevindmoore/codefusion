import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/host_log.dart';
import 'package:connectivity/connectivity.dart';
import 'package:connectivity/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Listens on all of this Mac's network addresses for phones on the same
/// network. Every connection must complete the Noise handshake with the
/// Host's key before anything reaches the Host protocol; a plain client is
/// dropped at its first frame.
class LanListener {
  LanListener({
    required this.hostKey,
    required this.onClient,
    required this.log,
    this.address,
  });

  final NoiseKeyPair hostKey;
  final void Function(WebSocketChannel channel) onClient;
  final HostLog log;

  /// Bind address; all IPv4 interfaces unless a test narrows it.
  final InternetAddress? address;

  HttpServer? _server;
  final Set<WebSocketChannel> _sessions = {};
  int _handshaking = 0;

  /// Largest WebSocket frame or message a phone may send: one encrypted
  /// record (Noise's 64 KiB limit plus its kind byte). Checked on the raw
  /// bytes, before `dart:io` would buffer a frame of any size.
  static const maxFrameBytes = NoiseNkHandshake.maxMessageLength + 1;

  /// Connections still in the Noise handshake; more are refused at once.
  static const maxHandshaking = 8;

  /// Phone sessions at once; more are refused.
  static const maxSessions = 32;

  int? get port => _server?.port;
  bool get isListening => _server != null;

  /// [loopbackOnly] listens on this Mac only, for a tunnel running here.
  Future<void> start(int port, {bool loopbackOnly = false}) async {
    if (_server != null) return;
    final server = _server = await HttpServer.bind(
      loopbackOnly
          ? InternetAddress.loopbackIPv4
          : address ?? InternetAddress.anyIPv4,
      port,
    );
    server.listen((request) => unawaited(_serve(request)));
    log.info('remote', 'listening for phones on port ${server.port}');
  }

  Future<void> _serve(HttpRequest request) async {
    if (_handshaking >= maxHandshaking || _sessions.length >= maxSessions) {
      request.response.statusCode = HttpStatus.serviceUnavailable;
      await request.response.close().catchError((_) {});
      return;
    }
    _handshaking++;
    try {
      final raw = await LimitedWebSocketUpgrade.upgrade(
        request,
        maxFrameBytes: maxFrameBytes,
        pingInterval: const Duration(seconds: 30),
      );
      if (raw == null) return;
      final secure = await SecureWebSocketChannel.accept(
        raw,
        hostKey: hostKey,
        timeout: const Duration(seconds: 10),
        // Until the access token checks out (the Host lifts it then).
        maxMessageBytes: SecureWebSocketChannel.preAuthMaxMessageBytes,
      );
      if (_server == null) {
        await secure.sink.close();
        return;
      }
      _sessions.add(secure);
      unawaited(secure.sink.done.whenComplete(() => _sessions.remove(secure)));
      onClient(secure);
    } catch (e) {
      log.warn('remote', 'Wi-Fi handshake refused: $e');
    } finally {
      _handshaking--;
    }
  }

  /// Stops listening and ends every session that came in this way.
  Future<void> stop() async {
    final server = _server;
    _server = null;
    for (final s in _sessions.toList()) {
      // 1000: WebSocket clients refuse other 1xxx codes on close().
      await s.sink.close(1000, 'Phone access turned off');
    }
    _sessions.clear();
    await server?.close(force: true);
  }

  /// IPv4 addresses a phone on the same network (or the same Tailscale
  /// network) could use, best first: home-network ranges before the
  /// Tailscale range.
  static Future<List<String>> phoneReachableAddresses() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    );
    final private = <String>[];
    final tailnet = <String>[];
    for (final iface in interfaces) {
      for (final addr in iface.addresses) {
        final octets = addr.address.split('.').map(int.parse).toList();
        final (a, b) = (octets[0], octets[1]);
        if (a == 10 ||
            (a == 172 && b >= 16 && b <= 31) ||
            (a == 192 && b == 168)) {
          private.add(addr.address);
        } else if (a == 100 && b >= 64 && b <= 127) {
          tailnet.add(addr.address);
        }
      }
    }
    return [...private, ...tailnet];
  }
}
