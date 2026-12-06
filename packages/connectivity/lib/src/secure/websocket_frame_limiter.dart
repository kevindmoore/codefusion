import 'dart:async';
import 'dart:typed_data';

import 'package:connectivity/src/secure/websocket_frame_too_large.dart';

export 'package:connectivity/src/secure/websocket_frame_too_large.dart';

/// Watches the raw bytes a WebSocket client sends (RFC 6455 frames) and
/// stops the connection as soon as a frame header announces more than
/// [maxFrameBytes], or a fragmented message adds up to more than
/// [maxMessageBytes].
///
/// The WebSocket implementations in `dart:io` and `web_socket_channel`
/// buffer a whole message before handing it on, with no size limit, so one
/// multi-gigabyte frame from an unauthenticated peer would exhaust the
/// Host's memory. This sits in front of them and reads only frame headers:
/// payload bytes pass straight through, and nothing is buffered beyond one
/// header (at most 14 bytes).
class WebSocketFrameLimiter
    extends StreamTransformerBase<List<int>, List<int>> {
  const WebSocketFrameLimiter({
    required this.maxFrameBytes,
    int? maxMessageBytes,
    this.onViolation,
  }) : maxMessageBytes = maxMessageBytes ?? maxFrameBytes;

  final int maxFrameBytes;
  final int maxMessageBytes;

  /// Called once when a limit is broken, e.g. to destroy the socket.
  final void Function(WebSocketFrameTooLarge error)? onViolation;

  @override
  Stream<List<int>> bind(Stream<List<int>> stream) {
    final state = _FrameState(this);
    late final StreamController<List<int>> out;
    StreamSubscription<List<int>>? sub;
    out = StreamController<List<int>>(
      onListen: () {
        sub = stream.listen(
          (chunk) {
            if (state.failed) return;
            final error = state.scan(chunk);
            if (error == null) {
              out.add(chunk is Uint8List ? chunk : Uint8List.fromList(chunk));
              return;
            }
            // The chunk holding the oversized header is not passed on.
            out.addError(error);
            unawaited(sub?.cancel());
            unawaited(out.close());
            onViolation?.call(error);
          },
          onError: (Object e, StackTrace st) {
            if (!out.isClosed) out.addError(e, st);
          },
          onDone: () {
            if (!out.isClosed) unawaited(out.close());
          },
        );
      },
      onPause: () => sub?.pause(),
      onResume: () => sub?.resume(),
      onCancel: () => sub?.cancel(),
    );
    return out.stream;
  }
}

class _FrameState {
  _FrameState(this.limits);

  final WebSocketFrameLimiter limits;
  final _header = <int>[];
  int _payloadLeft = 0;
  int _messageBytes = 0;
  bool failed = false;

  /// Reads the frame headers in [chunk]. Returns the error for the first
  /// limit broken.
  WebSocketFrameTooLarge? scan(List<int> chunk) {
    var i = 0;
    while (i < chunk.length) {
      if (_payloadLeft > 0) {
        final take = _payloadLeft < chunk.length - i
            ? _payloadLeft
            : chunk.length - i;
        _payloadLeft -= take;
        i += take;
        continue;
      }
      _header.add(chunk[i++]);
      final error = _tryHeader();
      if (error != null) {
        failed = true;
        return error;
      }
    }
    return null;
  }

  WebSocketFrameTooLarge? _tryHeader() {
    if (_header.length < 2) return null;
    final masked = _header[1] & 0x80 != 0;
    final len7 = _header[1] & 0x7f;
    final extLen = len7 == 126 ? 2 : (len7 == 127 ? 8 : 0);
    final needed = 2 + extLen + (masked ? 4 : 0);
    if (_header.length < needed) return null;
    var length = len7;
    if (extLen > 0) {
      length = 0;
      for (var k = 0; k < extLen; k++) {
        // A length above 2^53 would overflow; anything that big is refused.
        if (k < extLen - 7 && _header[2 + k] != 0) {
          return const WebSocketFrameTooLarge('frame length overflow');
        }
        length = length * 256 + _header[2 + k];
      }
    }
    final fin = _header[0] & 0x80 != 0;
    final opcode = _header[0] & 0x0f;
    _header.clear();
    if (length > limits.maxFrameBytes) {
      return WebSocketFrameTooLarge(
        'frame of $length bytes (limit ${limits.maxFrameBytes})',
      );
    }
    if (opcode < 8) {
      // Data or continuation frame: count toward the message.
      _messageBytes += length;
      if (_messageBytes > limits.maxMessageBytes) {
        return WebSocketFrameTooLarge(
          'message of $_messageBytes bytes (limit ${limits.maxMessageBytes})',
        );
      }
      if (fin) _messageBytes = 0;
    }
    _payloadLeft = length;
    return null;
  }
}
