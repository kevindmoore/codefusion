import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Reconnects as soon as the phone changes network (Wi-Fi ↔ cellular).
///
/// A socket opened on the old network is dead after a switch, but the app
/// only noticed when two heartbeats went unanswered (about 40 s). This
/// checks the connection the moment the network changes instead.
class NetworkWatcher {
  NetworkWatcher({required this.changes, required this.onNetworkChanged});

  /// The platform's connectivity updates, e.g.
  /// `Connectivity().onConnectivityChanged`.
  final Stream<List<ConnectivityResult>> changes;

  /// Called when the phone is online over a different set of networks than
  /// before. Not called when it goes offline: there is nothing to reach.
  final Future<void> Function() onNetworkChanged;

  StreamSubscription<List<ConnectivityResult>>? _sub;
  Set<ConnectivityResult>? _last;

  void start() {
    _sub ??= changes.listen(_onChange);
  }

  void _onChange(List<ConnectivityResult> results) {
    final now = results.toSet();
    final previous = _last;
    _last = now;
    // Android and iOS report the current network on listen; that is the
    // starting point, not a change (the app is connecting already).
    if (previous == null) return;
    final online = now.any((r) => r != ConnectivityResult.none);
    if (!online) return;
    if (previous.length == now.length && previous.containsAll(now)) return;
    unawaited(onNetworkChanged().catchError((Object _) {}));
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    _sub = null;
  }
}
