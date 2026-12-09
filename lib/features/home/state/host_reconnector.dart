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
    this.onAttempting,
    this.onFailed,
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

  /// True while an attempt is running, false once it ends either way, so
  /// the app can show "Reconnecting…" rather than a silent spinner-less wait.
  final void Function(bool attempting)? onAttempting;

  /// An attempt failed; another is scheduled.
  final void Function(Object error)? onFailed;

  /// Waits between attempts; the last one repeats until it works.
  final List<Duration> delays;

  StreamSubscription<void>? _sub;
  Timer? _timer;
  Future<void>? _inFlight;
  bool _disposed = false;
  int _attempt = 0;

  /// Starts watching [client] for drops. Safe to call after every connect.
  void watch() {
    _sub ??= client.connectionLost.listen((_) {
      onLost();
      _schedule();
    });
  }

  /// Tries at once, e.g. when the app comes back to the foreground or the
  /// phone switches networks. A socket that still looks connected is pinged
  /// first (waiting up to [aliveTimeout]), since it may have died while the
  /// phone slept or when its old network went away.
  Future<void> reconnectNow({
    Duration aliveTimeout = const Duration(seconds: 10),
  }) async {
    if (_disposed) return;
    if (client.isConnected && await client.checkAlive(timeout: aliveTimeout)) {
      return;
    }
    _timer?.cancel();
    // Retrying by hand starts the backoff over: the next automatic try
    // comes soon rather than after the longest wait.
    _attempt = 0;
    await _try();
  }

  /// Stops any scheduled retry, e.g. after the phone is unpaired.
  void cancel() {
    _timer?.cancel();
    _timer = null;
    _attempt = 0;
  }

  void _schedule() {
    if (_disposed || client.isConnected) return;
    _timer?.cancel();
    final delay = delays[_attempt.clamp(0, delays.length - 1)];
    _attempt++;
    _timer = Timer(delay, _try);
  }

  Future<void> _try() {
    if (_inFlight != null) return _inFlight!;
    if (_disposed || client.isConnected) return Future.value();
    final run = () async {
      onAttempting?.call(true);
      try {
        await client.connect(resumeEvents: true);
        _attempt = 0;
        onAttempting?.call(false);
        await onRestored();
      } catch (e) {
        onAttempting?.call(false);
        onFailed?.call(e);
        _schedule();
      } finally {
        _inFlight = null;
      }
    }();
    _inFlight = run;
    return run;
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _sub?.cancel();
  }
}
