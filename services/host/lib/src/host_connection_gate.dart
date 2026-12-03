import 'dart:async';
import 'dart:convert';

import 'package:codefusion_host/src/host_access_token.dart';
import 'package:core/core.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Enforces the Host access token per WebSocket connection.
///
/// When [accessToken] is set, a connection must send
/// [HostMethods.hostAuthenticate] with the token before anything else. Any
/// other first request, a wrong token, or silence past [authTimeout] closes
/// the socket. Unadmitted sockets never receive broadcast events.
///
/// A `null` token disables enforcement; only in-process tests do that. The
/// Host executable always supplies one.
class HostConnectionGate {
  HostConnectionGate({
    required this.accessToken,
    this.authTimeout = const Duration(seconds: 10),
  });

  /// Application close codes (RFC 6455 reserves 4000-4999 for apps; every
  /// WebSocket implementation accepts them on `close()`).
  static const closeUnauthorized = 4401;
  static const closeBadRequest = 4400;

  final String? accessToken;
  final Duration authTimeout;
  final Set<WebSocketChannel> _admitted = {};
  final Map<WebSocketChannel, Timer> _deadlines = {};

  bool get enforcing => accessToken != null;

  bool isAdmitted(WebSocketChannel channel) =>
      !enforcing || _admitted.contains(channel);

  void opened(WebSocketChannel channel) {
    if (!enforcing) return;
    _deadlines[channel] = Timer(authTimeout, () {
      if (!_admitted.contains(channel)) {
        unawaited(
          channel.sink.close(closeUnauthorized, 'Authentication timeout'),
        );
      }
    });
  }

  void closed(WebSocketChannel channel) {
    _admitted.remove(channel);
    _deadlines.remove(channel)?.cancel();
  }

  /// Rejects a frame that could not be parsed as a request envelope.
  /// Admitted clients keep their connection; anyone else is dropped.
  void rejectMalformed(WebSocketChannel channel) {
    if (isAdmitted(channel)) return;
    unawaited(channel.sink.close(closeBadRequest, 'Malformed request'));
  }

  /// Returns `true` when [req] may be dispatched. Authentication requests and
  /// rejections are answered here and return `false`.
  bool screen(WebSocketChannel channel, HostEnvelope req) {
    if (req.method == HostMethods.hostAuthenticate) {
      final ok =
          !enforcing ||
          HostAccessToken.matches(accessToken!, req.payload['token']);
      if (ok) {
        _admitted.add(channel);
        _deadlines.remove(channel)?.cancel();
        _reply(channel, req, HostEnvelopeType.response, {
          'authenticated': true,
        });
      } else {
        _refuse(channel, req, 'Invalid access token');
      }
      return false;
    }
    if (isAdmitted(channel)) return true;
    _refuse(channel, req, 'Authentication required');
    return false;
  }

  void _refuse(WebSocketChannel channel, HostEnvelope req, String message) {
    _reply(channel, req, HostEnvelopeType.error, {
      'message': message,
      'code': 'unauthorized',
    });
    unawaited(channel.sink.close(closeUnauthorized, message));
  }

  void _reply(
    WebSocketChannel channel,
    HostEnvelope req,
    HostEnvelopeType type,
    Map<String, Object?> payload,
  ) {
    channel.sink.add(
      jsonEncode(
        HostEnvelope(
          type: type,
          method: req.method,
          requestId: req.requestId,
          payload: payload,
        ).toJson(),
      ),
    );
  }
}
