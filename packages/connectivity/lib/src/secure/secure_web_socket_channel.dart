import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:connectivity/src/noise/noise_key_pair.dart';
import 'package:connectivity/src/noise/noise_nk_handshake.dart';
import 'package:connectivity/src/noise/noise_protocol_error.dart';
import 'package:connectivity/src/secure/secure_record_codec.dart';
import 'package:connectivity/src/secure/secure_web_socket_sink.dart';
import 'package:stream_channel/stream_channel.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// An end-to-end encrypted [WebSocketChannel] layered on a plain one.
///
/// Both ends run a Noise NK handshake first (see [NoiseNkHandshake]), then
/// every text message is sent as encrypted records (see
/// [SecureRecordCodec]). Anything in between (a Wi-Fi network, a relay
/// server) sees only ciphertext and cannot change, replay or reorder it.
///
/// It is a drop-in [WebSocketChannel]: [stream] yields decrypted `String`s
/// and [sink] encrypts the `String`s added to it.
class SecureWebSocketChannel extends StreamChannelMixin<dynamic>
    implements WebSocketChannel {
  SecureWebSocketChannel._(
    this._inner,
    this._sub,
    this._codec, {
    required this.handshakeHash,
  }) {
    _sub
      ..onData(_onFrame)
      ..onError((Object _) => _shutDown())
      ..onDone(_shutDown);
    sink = SecureWebSocketSink(
      inner: _inner.sink,
      seal: _codec.seal,
      isOpen: () => !_finished,
      onClose: _wipe,
    );
  }

  /// Close code sent when a frame fails to decrypt or breaks the framing.
  static const closeSecurityError = 4403;

  /// Identifies this protocol inside the handshake transcript.
  static final prologue = utf8.encode('codefusion-e2ee/1');
  static const _version = 0x01;

  /// Connects as the phone: proves the far end holds the private key for
  /// [hostPublicKey] before any application data is sent.
  static Future<SecureWebSocketChannel> initiate(
    WebSocketChannel inner, {
    required List<int> hostPublicKey,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final NoiseNkHandshake handshake;
    try {
      await inner.ready.timeout(timeout);
      handshake = await NoiseNkHandshake.initiator(
        remoteStatic: hostPublicKey,
        prologue: prologue,
      );
    } catch (_) {
      unawaited(inner.sink.close());
      rethrow;
    }
    return _run(
      inner,
      timeout,
      (frame, send) {
        final payload = handshake.readMessage(
          _expectKind(frame, SecureRecordCodec.kindReady),
        );
        _checkVersion(payload);
        return handshake;
      },
      start: SecureRecordCodec.frame(
        SecureRecordCodec.kindHello,
        handshake.writeMessage(const [_version]),
      ),
    );
  }

  /// Largest message a Host takes from a phone before it has proven it
  /// holds the access token (see [maxMessageBytes]). Enough for
  /// `host.authenticate`, far too little to exhaust memory.
  static const preAuthMaxMessageBytes = 16 * 1024;

  /// Accepts a phone on the Host side using the Host's static [hostKey].
  /// Incoming messages are limited to [maxMessageBytes] until raised.
  static Future<SecureWebSocketChannel> accept(
    WebSocketChannel inner, {
    required NoiseKeyPair hostKey,
    Duration timeout = const Duration(seconds: 15),
    int maxMessageBytes = SecureRecordCodec.defaultMaxMessageBytes,
  }) async {
    final NoiseNkHandshake handshake;
    try {
      handshake = await NoiseNkHandshake.responder(
        localStatic: hostKey,
        prologue: prologue,
      );
    } catch (_) {
      unawaited(inner.sink.close());
      rethrow;
    }
    return _run(inner, timeout, (frame, send) {
      final payload = handshake.readMessage(
        _expectKind(frame, SecureRecordCodec.kindHello),
      );
      _checkVersion(payload);
      send(
        SecureRecordCodec.frame(
          SecureRecordCodec.kindReady,
          handshake.writeMessage(const [_version]),
        ),
      );
      return handshake;
    }, maxMessageBytes: maxMessageBytes);
  }

  /// Waits for the one handshake frame this side expects, processes it
  /// synchronously inside the listener (so no later frame can slip past),
  /// and returns the established channel.
  static Future<SecureWebSocketChannel> _run(
    WebSocketChannel inner,
    Duration timeout,
    NoiseNkHandshake Function(Uint8List frame, void Function(Uint8List) send)
    onFirstFrame, {
    Uint8List? start,
    int maxMessageBytes = SecureRecordCodec.defaultMaxMessageBytes,
  }) {
    final done = Completer<SecureWebSocketChannel>();
    late final StreamSubscription<dynamic> sub;
    void fail(Object error) {
      if (done.isCompleted) return;
      unawaited(sub.cancel());
      unawaited(
        inner.sink.close(closeSecurityError, 'Secure handshake failed'),
      );
      done.completeError(error);
    }

    sub = inner.stream.listen(
      (data) {
        if (done.isCompleted) return;
        try {
          final handshake = onFirstFrame(_asBytes(data), inner.sink.add);
          final keys = handshake.split();
          done.complete(
            SecureWebSocketChannel._(
              inner,
              sub,
              SecureRecordCodec(
                send: keys.send,
                receive: keys.receive,
                maxMessageBytes: maxMessageBytes,
              ),
              handshakeHash: handshake.handshakeHash,
            ),
          );
        } catch (e) {
          fail(e);
        }
      },
      onError: fail,
      onDone: () => fail(
        StateError(
          'Connection closed during secure handshake'
          '${inner.closeReason == null ? '' : ': ${inner.closeReason}'}',
        ),
      ),
    );
    if (start != null) inner.sink.add(start);
    return done.future.timeout(
      timeout,
      onTimeout: () {
        fail(TimeoutException('Secure handshake timed out', timeout));
        return done.future;
      },
    );
  }

  final WebSocketChannel _inner;
  final StreamSubscription<dynamic> _sub;
  final SecureRecordCodec _codec;
  final _incoming = StreamController<dynamic>();
  bool _finished = false;
  int? _closeCode;
  String? _closeReason;

  /// The Noise handshake hash; identical on both ends of one session.
  final Uint8List handshakeHash;

  /// Largest incoming message; a larger one closes the session.
  int get maxMessageBytes => _codec.maxMessageBytes;
  set maxMessageBytes(int value) => _codec.maxMessageBytes = value;

  @override
  late final WebSocketSink sink;

  @override
  Stream<dynamic> get stream => _incoming.stream;

  @override
  Future<void> get ready => Future.value();

  @override
  String? get protocol => _inner.protocol;

  @override
  int? get closeCode => _closeCode ?? _inner.closeCode;

  @override
  String? get closeReason => _closeReason ?? _inner.closeReason;

  void _onFrame(dynamic data) {
    if (_finished) return;
    try {
      final text = _codec.open(_asBytes(data));
      if (text != null) _incoming.add(text);
    } catch (e) {
      // Nothing from a bad record is delivered; the session cannot recover.
      _closeCode = closeSecurityError;
      _closeReason = e is NoiseProtocolError ? e.message : 'Secure frame error';
      unawaited(_inner.sink.close(closeSecurityError, 'Secure channel error'));
      _shutDown();
    }
  }

  void _shutDown() {
    if (_finished) return;
    _wipe();
    unawaited(_sub.cancel());
    unawaited(_incoming.close());
  }

  void _wipe() {
    _finished = true;
    _codec.destroy();
  }

  static Uint8List _asBytes(dynamic data) {
    if (data is Uint8List) return data;
    if (data is List<int>) return Uint8List.fromList(data);
    throw const NoiseProtocolError('expected a binary frame');
  }

  static Uint8List _expectKind(Uint8List frame, int kind) {
    if (frame.isEmpty || frame[0] != kind) {
      throw const NoiseProtocolError('unexpected handshake frame');
    }
    return frame.sublist(1);
  }

  static void _checkVersion(List<int> payload) {
    if (payload.length != 1 || payload[0] != _version) {
      throw const NoiseProtocolError('unsupported secure channel version');
    }
  }
}
