import 'dart:async';
import 'dart:convert';

import 'package:codefusion_relay/src/relay_close_codes.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// One phone connection through the relay, and the Host data socket that
/// serves it once attached.
///
/// Frames are forwarded unchanged (text stays text, binary stays binary).
/// The relay never looks inside them: they are end-to-end encrypted between
/// the phone and the Host.
class RelaySession {
  RelaySession({
    required this.hostId,
    required this.sid,
    required WebSocketChannel phone,
    required this.maxPendingBytes,
    required this.maxPendingFrames,
    required this.maxFrameBytes,
    required Duration attachTimeout,
    required this._onEnd,
  }) : _phone = phone {
    _attachTimer = Timer(
      attachTimeout,
      () => close(RelayCloseCodes.attachTimeout, 'Host did not answer'),
    );
    phone.stream.listen(
      _fromPhone,
      onDone: () => _peerClosed(fromPhone: true),
      onError: (Object _) => _peerClosed(fromPhone: true),
    );
  }

  final String hostId;
  final String sid;
  final int maxPendingBytes;
  final int maxPendingFrames;
  final int maxFrameBytes;

  final WebSocketChannel _phone;
  final void Function(RelaySession session) _onEnd;
  late final Timer _attachTimer;
  WebSocketChannel? _host;
  final List<Object> _pending = [];
  int _pendingBytes = 0;
  bool _ended = false;

  bool get isAttached => _host != null;
  bool get isEnded => _ended;

  /// Connects the Host's data socket: flushes what the phone sent while
  /// waiting, in order, then forwards both ways. Returns `false` when the
  /// session already ended or already has a Host socket.
  bool attach(WebSocketChannel host) {
    if (_ended || _host != null) return false;
    _attachTimer.cancel();
    _host = host;
    for (final frame in _pending) {
      host.sink.add(frame);
    }
    _pending.clear();
    _pendingBytes = 0;
    host.stream.listen(
      _fromHost,
      onDone: () => _peerClosed(fromPhone: false),
      onError: (Object _) => _peerClosed(fromPhone: false),
    );
    return true;
  }

  /// Ends the session, closing both sockets with [code].
  void close(int code, String reason) {
    if (_ended) return;
    _finish();
    unawaited(_phone.sink.close(code, reason));
    unawaited(_host?.sink.close(code, reason));
  }

  void _fromPhone(dynamic data) {
    if (_ended) return;
    final size = _frameSize(data);
    if (size > maxFrameBytes) {
      close(RelayCloseCodes.tooLarge, 'Frame too large');
      return;
    }
    final host = _host;
    if (host != null) {
      host.sink.add(data);
      return;
    }
    _pending.add(data as Object);
    _pendingBytes += size;
    if (_pending.length > maxPendingFrames || _pendingBytes > maxPendingBytes) {
      close(RelayCloseCodes.tooLarge, 'Too much data before the Host answered');
    }
  }

  void _fromHost(dynamic data) {
    if (_ended) return;
    if (_frameSize(data) > maxFrameBytes) {
      close(RelayCloseCodes.tooLarge, 'Frame too large');
      return;
    }
    _phone.sink.add(data);
  }

  /// One side went away: pass its close code on to the other side when it
  /// is a code a WebSocket may send (1000 or 3000-4999). Anything else (no
  /// status, a dropped connection, 1001) becomes a normal 1000 close, since
  /// `package:web_socket` throws for any other code.
  void _peerClosed({required bool fromPhone}) {
    if (_ended) return;
    final from = fromPhone ? _phone : _host!;
    final to = fromPhone ? _host : _phone;
    _finish();
    final code = from.closeCode;
    final forwardable = RelayCloseCodes.isForwardable(code);
    unawaited(
      to?.sink.close(
        forwardable ? code : RelayCloseCodes.normal,
        forwardable ? (from.closeReason ?? '') : 'Peer disconnected',
      ),
    );
    unawaited(from.sink.close());
  }

  void _finish() {
    _ended = true;
    _attachTimer.cancel();
    _pending.clear();
    _pendingBytes = 0;
    _onEnd(this);
  }

  /// Bytes in a frame. A text frame's UTF-8 size is at most three bytes per
  /// UTF-16 unit, so it is only counted exactly when it could be over.
  int _frameSize(dynamic data) {
    if (data is List<int>) return data.length;
    if (data is String) {
      return data.length * 3 <= maxFrameBytes
          ? data.length
          : utf8.encode(data).length;
    }
    return 0;
  }
}
