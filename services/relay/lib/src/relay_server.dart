import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_relay/src/relay_close_codes.dart';
import 'package:codefusion_relay/src/relay_ids.dart';
import 'package:codefusion_relay/src/relay_session.dart';
import 'package:connectivity/connectivity.dart';
import 'package:connectivity/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// The CodeFusion relay (protocol v1, see `docs/REMOTE_ACCESS.md`).
///
/// A Host keeps a control socket open at `/v1/host`, after proving it holds
/// the private key its id is derived from. A phone connects to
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
    this.maxUnproven = 256,
    this.attachTimeout = const Duration(seconds: 15),
    this.proofTimeout = const Duration(seconds: 10),
    this.pingInterval = const Duration(seconds: 30),
  });

  final int maxSessionsPerHost;
  final int maxPendingBytes;
  final int maxPendingFrames;

  /// Frames up to this size are forwarded; bigger ones close the session
  /// with `4413`. Frames over twice this are cut off on the raw bytes,
  /// before they are buffered, by destroying the socket.
  final int maxFrameBytes;
  final int maxHosts;

  /// Control sockets allowed to be waiting on their proof at once.
  final int maxUnproven;
  final Duration attachTimeout;

  /// How long a Host has to answer the key challenge.
  final Duration proofTimeout;

  /// WebSocket ping period; a peer that stops answering is dropped.
  final Duration? pingInterval;

  /// Control sockets only carry the small proof message.
  static const _maxControlFrameBytes = 4096;

  HttpServer? _server;

  /// The live control socket for each connected Host.
  final Map<String, WebSocketChannel> _controls = {};

  /// Control sockets still being challenged.
  final Set<WebSocketChannel> _unproven = {};

  /// Sessions per Host id, both waiting for the Host and attached.
  final Map<String, Map<String, RelaySession>> _sessions = {};

  int get port => _server!.port;

  /// Hosts with a live, proven control socket.
  int get hostCount => _controls.length;

  /// Sessions waiting for or attached to a Host, across all Hosts.
  int get sessionCount =>
      _sessions.values.fold(0, (sum, sessions) => sum + sessions.length);

  /// Binds to [address] (loopback by default: a TLS reverse proxy such as
  /// Caddy sits in front) and starts serving.
  Future<void> start({InternetAddress? address, int port = 8080}) async {
    final server = await HttpServer.bind(
      address ?? InternetAddress.loopbackIPv4,
      port,
    );
    _server = server;
    server.listen((request) => unawaited(_handle(request)));
  }

  /// Closes every socket and stops listening.
  Future<void> stop() async {
    for (final sessions in _sessions.values.toList()) {
      for (final session in sessions.values.toList()) {
        session.close(RelayCloseCodes.relayStopping, 'Relay stopping');
      }
    }
    for (final control in [..._controls.values, ..._unproven]) {
      unawaited(
        control.sink.close(RelayCloseCodes.relayStopping, 'Relay stopping'),
      );
    }
    _controls.clear();
    _unproven.clear();
    _sessions.clear();
    await _server?.close(force: true);
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      final params = request.uri.queryParameters;
      final id = params['id'];
      switch (request.uri.path) {
        case '/health':
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({'status': 'ok'}));
          await request.response.close();
        case '/v1/host':
          final key = RelayHostProof.decode(params['key']);
          if (!RelayIds.isValid(id) || key == null) {
            return await _respond(request, 400, 'Invalid host id or key');
          }
          if (RelayHostProof.hostIdFor(key) != id) {
            return await _respond(
              request,
              403,
              'Host id does not match the key',
            );
          }
          final channel = await _upgrade(request, _maxControlFrameBytes);
          if (channel != null) unawaited(_onControl(id!, key, channel));
        case '/v1/client':
          if (!RelayIds.isValid(id)) {
            return await _respond(request, 400, 'Invalid host id');
          }
          final channel = await _upgrade(request, 2 * maxFrameBytes);
          if (channel != null) _onPhone(id!, channel);
        case '/v1/host/session':
          final sid = params['sid'];
          if (!RelayIds.isValid(id) || !RelayIds.isValid(sid)) {
            return await _respond(request, 400, 'Invalid host or session id');
          }
          final channel = await _upgrade(request, 2 * maxFrameBytes);
          if (channel != null) _onHostData(id!, sid!, channel);
        default:
          return await _respond(request, 404, 'Not found');
      }
    } catch (_) {
      // A client that vanishes mid-request; nothing to clean up.
    }
  }

  Future<WebSocketChannel?> _upgrade(HttpRequest request, int maxBytes) =>
      LimitedWebSocketUpgrade.upgrade(
        request,
        maxFrameBytes: maxBytes,
        pingInterval: pingInterval,
      );

  static Future<void> _respond(HttpRequest request, int status, String body) {
    request.response
      ..statusCode = status
      ..write(body);
    return request.response.close();
  }

  /// Challenges a new control socket and registers it once the Host proves
  /// it holds the private key for [id].
  Future<void> _onControl(
    String id,
    List<int> hostKey,
    WebSocketChannel channel,
  ) async {
    if (_unproven.length >= maxUnproven) {
      _reject(channel, RelayCloseCodes.tooMany, 'Relay is busy');
      return;
    }
    // Registered before the first await so a stop() in between closes it.
    _unproven.add(channel);
    final challenge = await RelayHostProof.newChallenge();
    final answer = Completer<String?>();
    // Stays subscribed after the proof so the socket keeps draining.
    channel.stream.listen(
      (message) {
        if (answer.isCompleted) return;
        String? proof;
        try {
          final msg = (jsonDecode(message as String) as Map)
              .cast<String, Object?>();
          if (msg['type'] == 'proof') proof = msg['mac'] as String?;
        } catch (_) {
          // Anything else is a failed proof.
        }
        answer.complete(proof);
      },
      onDone: () {
        if (!answer.isCompleted) answer.complete(null);
        _controlClosed(id, channel);
      },
      onError: (Object _) {
        if (!answer.isCompleted) answer.complete(null);
        _controlClosed(id, channel);
      },
    );
    channel.sink.add(
      jsonEncode({
        'type': 'challenge',
        'key': RelayHostProof.encode(challenge.key.publicKey),
        'nonce': RelayHostProof.encode(challenge.nonce),
      }),
    );
    final proof = await answer.future.timeout(
      proofTimeout,
      onTimeout: () => null,
    );
    final proven = RelayHostProof.verify(
      relayKey: challenge.key,
      hostPublicKey: hostKey,
      hostId: id,
      nonce: challenge.nonce,
      proof: proof,
    );
    challenge.key.destroy();
    if (!_unproven.remove(channel)) return; // closed or relay stopped
    if (!proven) {
      unawaited(
        channel.sink.close(
          RelayCloseCodes.proofFailed,
          'Host key proof failed',
        ),
      );
      return;
    }
    _register(id, channel);
  }

  void _register(String id, WebSocketChannel channel) {
    final previous = _controls[id];
    if (previous == null && _controls.length >= maxHosts) {
      unawaited(channel.sink.close(RelayCloseCodes.tooMany, 'Relay is full'));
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
    channel.sink.add(jsonEncode({'type': 'registered'}));
    // A session announced to the replaced connection may never be answered,
    // so the new connection hears about every session still waiting.
    for (final session in _sessions[id]?.values.toList() ?? <RelaySession>[]) {
      if (!session.isAttached) _announce(channel, session.sid);
    }
  }

  /// A Host went offline: sessions still waiting for it can never attach.
  /// Attached sessions run on their own sockets and keep going.
  void _controlClosed(String id, WebSocketChannel channel) {
    _unproven.remove(channel);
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

  /// Session ids are random and only ever sent to the proven control
  /// socket, so knowing one shows the data socket comes from that Host.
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
