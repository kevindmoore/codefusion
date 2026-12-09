import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:codefusion_host/src/host_log.dart';
import 'package:connectivity/connectivity.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Keeps this Host registered with a relay so phones away from home can
/// reach it, and opens one end-to-end encrypted session per phone.
///
/// The relay only forwards frames. Each session's Noise handshake runs
/// between the phone and this Host, so the relay never holds a key and a
/// relay that misbehaves can drop sessions but not read or alter them.
class RelayConnector {
  RelayConnector({
    required this.relayBase,
    required this.hostId,
    required this.hostKey,
    required this.onClient,
    required this.log,
    WebSocketChannel Function(Uri uri)? connect,
    this.maxSessions = 16,
  }) : _connect = connect ?? WebSocketChannel.connect;

  /// Normalized `ws://` or `wss://` base, see [parseBase].
  final Uri relayBase;
  final String hostId;
  final NoiseKeyPair hostKey;
  final void Function(WebSocketChannel channel) onClient;
  final HostLog log;

  /// Caps sessions a relay can make this Host open at once.
  final int maxSessions;
  final WebSocketChannel Function(Uri uri) _connect;

  WebSocketChannel? _control;
  Timer? _retry;
  int _failures = 0;
  DateTime? _connectedAt;
  bool _stopped = true;
  final Set<WebSocketChannel> _sessions = {};

  /// `connecting`, `connected` or `offline`.
  String status = 'offline';
  String? lastError;

  /// Turns user input (`relay.example.com`, `https://...`, `wss://...`)
  /// into a WebSocket base URI, or `null` when it is not a usable address.
  static Uri? parseBase(String raw) {
    final trimmed = raw.replaceAll(RegExp(r'\s'), '');
    if (trimmed.isEmpty) return null;
    var text = trimmed;
    final lower = text.toLowerCase();
    if (lower.startsWith('https://')) {
      text = 'wss://${text.substring(8)}';
    } else if (lower.startsWith('http://')) {
      text = 'ws://${text.substring(7)}';
    } else if (!text.contains('://')) {
      text = 'wss://$text';
    }
    final uri = Uri.tryParse(text);
    if (uri == null ||
        (uri.scheme != 'ws' && uri.scheme != 'wss') ||
        uri.host.isEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }
    final path = uri.path.endsWith('/')
        ? uri.path.substring(0, uri.path.length - 1)
        : uri.path;
    return uri.replace(path: path);
  }

  /// The address phones connect to for this Host.
  static Uri phoneUri(Uri base, String hostId) => base.replace(
    path: '${base.path}/v1/client',
    queryParameters: {'id': hostId},
  );

  /// The relay checks [hostId] against this key, then challenges the Host
  /// to prove it holds the private half.
  Uri get _controlUri => relayBase.replace(
    path: '${relayBase.path}/v1/host',
    queryParameters: {
      'id': hostId,
      'key': RelayHostProof.encode(hostKey.publicKey),
    },
  );

  Uri _sessionUri(String sid) => relayBase.replace(
    path: '${relayBase.path}/v1/host/session',
    queryParameters: {'id': hostId, 'sid': sid},
  );

  void start() {
    if (!_stopped) return;
    _stopped = false;
    unawaited(_open());
  }

  /// Disconnects from the relay and ends every relayed session.
  Future<void> stop() async {
    _stopped = true;
    _retry?.cancel();
    _retry = null;
    final control = _control;
    _control = null;
    status = 'offline';
    await control?.sink.close(1000);
    for (final s in _sessions.toList()) {
      // 1000: WebSocket clients refuse other 1xxx codes on close().
      await s.sink.close(1000, 'Relay turned off');
    }
    _sessions.clear();
  }

  Future<void> _open() async {
    if (_stopped) return;
    status = 'connecting';
    final control = _connect(_controlUri);
    _control = control;
    try {
      await control.ready.timeout(const Duration(seconds: 15));
    } catch (e) {
      _dropped(control, 'could not reach relay: $e');
      return;
    }
    if (_stopped || !identical(_control, control)) {
      await control.sink.close(1000);
      return;
    }
    // Stays `connecting` until the relay accepts the key proof.
    control.stream.listen(
      (raw) => _onNotice(control, raw),
      onError: (Object e) => _dropped(control, 'relay error: $e'),
      onDone: () => _dropped(
        control,
        'relay closed the connection'
        '${control.closeReason == null ? '' : ': ${control.closeReason}'}',
      ),
    );
  }

  void _onNotice(WebSocketChannel control, dynamic raw) {
    try {
      final msg = (jsonDecode(raw as String) as Map).cast<String, Object?>();
      switch (msg['type']) {
        case 'challenge':
          _answerChallenge(control, msg);
        case 'registered':
          status = 'connected';
          lastError = null;
          _connectedAt = DateTime.now();
          log.info('remote', 'connected to relay ${relayBase.host}');
        case 'session':
          final sid = msg['sid'];
          if (sid is String) unawaited(_openSession(sid));
      }
    } catch (_) {
      // Unknown or malformed notices from a newer relay are ignored.
    }
  }

  /// Proves to the relay that this Host holds the key its id comes from.
  void _answerChallenge(WebSocketChannel control, Map<String, Object?> msg) {
    final relayKey = RelayHostProof.decode(msg['key'] as String?);
    final nonce = RelayHostProof.decode(
      msg['nonce'] as String?,
      length: RelayHostProof.nonceLength,
    );
    if (relayKey == null || nonce == null) return;
    control.sink.add(
      jsonEncode({
        'type': 'proof',
        'mac': RelayHostProof.respond(
          hostKey: hostKey,
          hostId: hostId,
          relayPublicKey: relayKey,
          nonce: nonce,
        ),
      }),
    );
  }

  Future<void> _openSession(String sid) async {
    if (_stopped || _sessions.length >= maxSessions) return;
    final raw = _connect(_sessionUri(sid));
    _sessions.add(raw);
    try {
      final secure = await SecureWebSocketChannel.accept(
        raw,
        hostKey: hostKey,
        timeout: const Duration(seconds: 15),
        // Until the access token checks out (the Host lifts it then).
        maxMessageBytes: SecureWebSocketChannel.preAuthMaxMessageBytes,
      );
      _sessions
        ..remove(raw)
        ..add(secure);
      if (_stopped) {
        await secure.sink.close(1000);
        return;
      }
      unawaited(secure.sink.done.whenComplete(() => _sessions.remove(secure)));
      onClient(secure);
    } catch (e) {
      _sessions.remove(raw);
      log.warn('remote', 'relayed phone handshake refused: $e');
    }
  }

  void _dropped(WebSocketChannel control, String reason) {
    if (!identical(_control, control)) return;
    _control = null;
    status = 'offline';
    lastError = reason;
    if (_stopped) return;
    // A connection that stayed up a while was healthy, so start the backoff
    // over; one the relay closes at once (for example, full) keeps backing off.
    final up = _connectedAt;
    _connectedAt = null;
    if (up != null && DateTime.now().difference(up).inSeconds >= 30) {
      _failures = 0;
    }
    _failures += 1;
    // 1 s, 2 s, 4 s ... capped at 30 s.
    final delay = Duration(seconds: min(30, 1 << min(_failures - 1, 5)));
    log.warn('remote', '$reason; retrying in ${delay.inSeconds}s');
    _retry = Timer(delay, () => unawaited(_open()));
  }
}
