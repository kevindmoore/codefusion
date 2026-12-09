/// WebSocket close codes the relay sends. RFC 6455 reserves 4000-4999 for
/// applications; `package:web_socket` throws for anything but 1000 and
/// 3000-4999, so the relay never sends another 1xxx code.
abstract final class RelayCloseCodes {
  /// Normal closure; also used when a peer left with a code that cannot be
  /// forwarded (no status, dropped connection, 1001).
  static const normal = 1000;

  /// A Host did not prove it holds the private key for its id.
  static const proofFailed = 4401;

  /// The Host is not connected, or the session id is unknown or taken.
  static const hostOffline = 4404;

  /// A newer control connection for the same Host replaced this one.
  static const replaced = 4409;

  /// Too much buffered before the Host attached, or a frame over the limit.
  static const tooLarge = 4413;

  /// Too many sessions for this Host, or too many Hosts on the relay.
  static const tooMany = 4429;

  /// The Host did not attach a data socket in time.
  static const attachTimeout = 4504;

  /// The relay is shutting down.
  static const relayStopping = 4503;

  /// Whether [code] can be passed on to the other side of a session.
  static bool isForwardable(int? code) =>
      code != null && (code == 1000 || (code >= 3000 && code <= 4999));
}
