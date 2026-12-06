import 'dart:async';
import 'dart:typed_data';

import 'package:web_socket_channel/web_socket_channel.dart';

/// The sending half of a secure channel: encrypts each `String` added and
/// writes the resulting record frames to the underlying socket in order.
///
/// Adding after the channel has closed is ignored, matching how the Host
/// treats a client that disconnected while an event was being broadcast.
class SecureWebSocketSink implements WebSocketSink {
  SecureWebSocketSink({
    required this._inner,
    required this._seal,
    required this._isOpen,
    required this._onClose,
  });

  final WebSocketSink _inner;
  final List<Uint8List> Function(String text) _seal;
  final bool Function() _isOpen;
  final void Function() _onClose;

  @override
  void add(dynamic data) {
    if (data is! String) {
      throw ArgumentError.value(data, 'data', 'Secure channels carry text');
    }
    if (!_isOpen()) return;
    for (final frame in _seal(data)) {
      _inner.add(frame);
    }
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _inner.addError(error, stackTrace);

  @override
  Future<void> addStream(Stream<dynamic> stream) async {
    await for (final data in stream) {
      add(data);
    }
  }

  @override
  Future<dynamic> close([int? closeCode, String? closeReason]) {
    _onClose();
    return _inner.close(closeCode, closeReason);
  }

  @override
  Future<dynamic> get done => _inner.done;
}
