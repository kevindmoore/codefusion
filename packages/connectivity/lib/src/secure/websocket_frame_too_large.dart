/// Thrown into the stream when a peer announces a WebSocket frame or
/// message larger than allowed.
class WebSocketFrameTooLarge implements Exception {
  const WebSocketFrameTooLarge(this.message);

  final String message;

  @override
  String toString() => 'WebSocketFrameTooLarge: $message';
}
