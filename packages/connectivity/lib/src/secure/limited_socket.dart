import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:connectivity/src/secure/websocket_frame_limiter.dart';

/// A [Socket] whose incoming bytes pass through a [WebSocketFrameLimiter]
/// first; everything else goes straight to the real socket. Lets
/// `WebSocket.fromUpgradedSocket` run on a size-limited byte stream. A
/// broken limit destroys the real socket.
class LimitedSocket extends StreamView<Uint8List> implements Socket {
  LimitedSocket._(this._socket, Stream<Uint8List> limited) : super(limited);

  factory LimitedSocket(Socket socket, {required int maxFrameBytes}) {
    final limited = socket
        .cast<List<int>>()
        .transform(
          WebSocketFrameLimiter(
            maxFrameBytes: maxFrameBytes,
            onViolation: (_) => socket.destroy(),
          ),
        )
        .map((b) => b is Uint8List ? b : Uint8List.fromList(b));
    return LimitedSocket._(socket, limited);
  }

  final Socket _socket;

  @override
  Encoding get encoding => _socket.encoding;

  @override
  set encoding(Encoding value) => _socket.encoding = value;

  @override
  void add(List<int> data) => _socket.add(data);

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _socket.addError(error, stackTrace);

  @override
  Future<void> addStream(Stream<List<int>> stream) => _socket.addStream(stream);

  @override
  Future<void> close() => _socket.close();

  @override
  Future<void> get done => _socket.done;

  @override
  Future<void> flush() => _socket.flush();

  @override
  void write(Object? object) => _socket.write(object);

  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) =>
      _socket.writeAll(objects, separator);

  @override
  void writeCharCode(int charCode) => _socket.writeCharCode(charCode);

  @override
  void writeln([Object? object = '']) => _socket.writeln(object);

  @override
  InternetAddress get address => _socket.address;

  @override
  InternetAddress get remoteAddress => _socket.remoteAddress;

  @override
  int get port => _socket.port;

  @override
  int get remotePort => _socket.remotePort;

  @override
  void destroy() => _socket.destroy();

  @override
  bool setOption(SocketOption option, bool enabled) =>
      _socket.setOption(option, enabled);

  @override
  Uint8List getRawOption(RawSocketOption option) =>
      _socket.getRawOption(option);

  @override
  void setRawOption(RawSocketOption option) => _socket.setRawOption(option);
}
