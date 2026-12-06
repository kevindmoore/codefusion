import 'dart:async';

import 'package:host_client/host_client.dart';

/// Brings the connection to the Host back after it drops, then lets the
/// app catch up on what it missed.
///
/// Without this a phone stayed "connected" after the Host restarted or the
/// network changed: the socket was gone, nothing reconnected, and changes
/// made on the Mac (a new chat) never appeared.
class HostReconnector {
  HostReconnector({
    required this.client,
    required this.onLost,
    required this.onRestored,
    this.delays = const [
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 5),
      Duration(seconds: 10),
      Duration(seconds: 30),
    ],
  });

  final HostClient client;

  /// The connection dropped; the app shows it is offline.
  final void Function() onLost;

  /// Connected again; the app reloads what may have changed meanwhile.
  final Future<void> Function() onRestored;

  /// Waits between attempts; the last one repeats until it works.
  final List<Duration> delays;

  StreamSubscription<void>? _sub;
  Timer? _timer;
  bool _trying = false;
  bool _disposed = false;
  int _attempt = 0;

  /// Starts watching [client] for drops. Safe to call after every connect.
  void watch() {
    _sub ??= client.connectionLost.listen((_) {
      onLost();
      _schedule();
    });
  }

  /// Tries at once, e.g. when the app comes back to the foreground. A socket
  /// that still looks connected is pinged first, since it may have died
  /// while the phone slept.
  Future<void> reconnectNow() async {
    if (_disposed) return;
    if (client.isConnected && await client.checkAlive()) return;
    _timer?.cancel();
    await _try();
  }

  void _schedule() {
    if (_disposed || client.isConnected) return;
    _timer?.cancel();
    final delay = delays[_attempt.clamp(0, delays.length - 1)];
    _attempt++;
    _timer = Timer(delay, _try);
  }

  Future<void> _try() async {
    if (_trying || _disposed || client.isConnected) return;
    _trying = true;
    try {
      await client.connect(resumeEvents: true);
      _attempt = 0;
      await onRestored();
    } catch (_) {
      _schedule();
    } finally {
      _trying = false;
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _sub?.cancel();
  }
}
