import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_relay/src/relay_close_codes.dart';
import 'package:codefusion_relay/src/relay_ids.dart';
import 'package:codefusion_relay/src/relay_session.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// The CodeFusion relay (protocol v1, see `docs/REMOTE_ACCESS.md`).
///
/// A Host keeps a control socket open at `/v1/host`. A phone connects to
/// `/v1/client`; the relay tells the Host about it, the Host opens a data
/// socket at `/v1/host/session`, and the relay forwards frames between the
/// two. Everything it forwards is end-to-end encrypted, so the relay holds
/// no secrets and needs no storage.
class RelayServer {
  RelayServer({
    this.maxSessionsPerHost = 8,
    this.maxPendingBytes = 256 * 1024,
    this.maxPendingFrames = 64,
    this.maxFrameBytes = 1024 * 1024,
    this.maxHosts = 10000,
    this.attachTimeout = const Duration(seconds: 15),
    this.pingInterval = const Duration(seconds: 30),
  });

  final int maxSessionsPerHost;
  final int maxPendingBytes;
  final int maxPendingFrames;
  final int maxFrameBytes;
  final int maxHosts;
  final Duration attachTimeout;

  /// WebSocket ping period; a peer that stops answering is dropped.
  final Duration? pingInterval;

  HttpServer? _server;

  /// The live control socket for each connected Host.
  final Map<String, WebSocketChannel> _controls = {};

  /// Sessions per Host id, both waiting for the Host and attached.
  final Map<String, Map<String, RelaySession>> _sessions = {};

  int get port => _server!.port;

  /// Hosts with a live control socket.
  int get hostCount => _controls.length;

  /// Sessions waiting for or attached to a Host, across all Hosts.
  int get sessionCount =>
      _sessions.values.fold(0, (sum, sessions) => sum + sessions.length);

  /// Binds to [address] (loopback by default: a TLS reverse proxy such as
  /// Caddy sits in front) and starts serving.
  Future<void> start({InternetAddress? address, int port = 8080}) async {
    _server = await shelf_io.serve(
      _handle,
      address ?? InternetAddress.loopbackIPv4,
      port,
    );
  }

  /// Closes every socket and stops listening.
  Future<void> stop() async {
    for (final sessions in _sessions.values.toList()) {
      for (final session in sessions.values.toList()) {
        session.close(RelayCloseCodes.relayStopping, 'Relay stopping');
      }
    }
    for (final control in _controls.values.toList()) {
      unawaited(
        control.sink.close(RelayCloseCodes.relayStopping, 'Relay stopping'),
      );
    }
    _controls.clear();
    _sessions.clear();
    await _server?.close(force: true);
  }

  FutureOr<Response> _handle(Request request) {
    final params = request.url.queryParameters;
    final id = params['id'];
    switch (request.url.path) {
      case 'health':
        return Response.ok(
          jsonEncode({'status': 'ok'}),
          headers: {'content-type': 'application/json'},
        );
      case 'v1/host':
        if (!RelayIds.isValid(id)) return _badRequest('Invalid host id');
        return _upgrade(request, (channel) => _onControl(id!, channel));
      case 'v1/client':
        if (!RelayIds.isValid(id)) return _badRequest('Invalid host id');
        return _upgrade(request, (channel) => _onPhone(id!, channel));
      case 'v1/host/session':
        final sid = params['sid'];
        if (!RelayIds.isValid(id) || !RelayIds.isValid(sid)) {
          return _badRequest('Invalid host or session id');
        }
        return _upgrade(request, (channel) => _onHostData(id!, sid!, channel));
      default:
        return Response.notFound('Not found');
    }
  }

  FutureOr<Response> _upgrade(
    Request request,
    void Function(WebSocketChannel channel) onConnect,
  ) => webSocketHandler(
    (WebSocketChannel channel, String? _) => onConnect(channel),
    pingInterval: pingInterval,
  )(request);

  static Response _badRequest(String message) => Response(400, body: message);

  void _onControl(String id, WebSocketChannel channel) {
    final previous = _controls[id];
    if (previous == null && _controls.length >= maxHosts) {
      _reject(channel, RelayCloseCodes.tooMany, 'Relay is full');
      return;
    }
    _controls[id] = channel;
    if (previous != null) {
      unawaited(
        previous.sink.close(
          RelayCloseCodes.replaced,
          'Replaced by a newer Host connection',
        ),
      );
    }
    // A session announced to the replaced connection may never be answered,
    // so the new connection hears about every session still waiting.
    for (final session in _sessions[id]?.values.toList() ?? <RelaySession>[]) {
      if (!session.isAttached) _announce(channel, session.sid);
    }
    channel.stream.listen(
      // The control socket only carries relay-to-Host notices.
      (_) {},
      onDone: () => _controlClosed(id, channel),
      onError: (Object _) => _controlClosed(id, channel),
    );
  }

  /// A Host went offline: sessions still waiting for it can never attach.
  /// Attached sessions run on their own sockets and keep going.
  void _controlClosed(String id, WebSocketChannel channel) {
    if (!identical(_controls[id], channel)) return;
    _controls.remove(id);
    for (final session in _sessions[id]?.values.toList() ?? <RelaySession>[]) {
      if (!session.isAttached) {
        session.close(RelayCloseCodes.hostOffline, 'Host offline');
      }
    }
  }

  void _onPhone(String id, WebSocketChannel channel) {
    final control = _controls[id];
    if (control == null) {
      _reject(channel, RelayCloseCodes.hostOffline, 'Host offline');
      return;
    }
    if ((_sessions[id]?.length ?? 0) >= maxSessionsPerHost) {
      _reject(channel, RelayCloseCodes.tooMany, 'Too many sessions');
      return;
    }
    final sessions = _sessions.putIfAbsent(id, () => {});
    var sid = RelayIds.newSessionId();
    while (sessions.containsKey(sid)) {
      sid = RelayIds.newSessionId();
    }
    sessions[sid] = RelaySession(
      hostId: id,
      sid: sid,
      phone: channel,
      maxPendingBytes: maxPendingBytes,
      maxPendingFrames: maxPendingFrames,
      maxFrameBytes: maxFrameBytes,
      attachTimeout: attachTimeout,
      onEnd: _sessionEnded,
    );
    _announce(control, sid);
  }

  void _onHostData(String id, String sid, WebSocketChannel channel) {
    final session = _sessions[id]?[sid];
    if (session == null || !session.attach(channel)) {
      _reject(channel, RelayCloseCodes.hostOffline, 'Unknown session');
    }
  }

  void _sessionEnded(RelaySession session) {
    final sessions = _sessions[session.hostId];
    if (sessions == null || !identical(sessions[session.sid], session)) return;
    sessions.remove(session.sid);
    if (sessions.isEmpty) _sessions.remove(session.hostId);
  }

  static void _announce(WebSocketChannel control, String sid) {
    control.sink.add(jsonEncode({'type': 'session', 'sid': sid}));
  }

  /// Closes a socket the relay will not serve. Its stream is drained so the
  /// closing handshake completes and the connection is released.
  static void _reject(WebSocketChannel channel, int code, String reason) {
    channel.stream.listen((_) {}, onError: (Object _) {});
    unawaited(channel.sink.close(code, reason));
  }
}
