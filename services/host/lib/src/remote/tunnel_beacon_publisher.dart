import 'dart:async';

import 'package:codefusion_host/src/host_log.dart';
import 'package:connectivity/connectivity.dart';

/// Keeps the tunnel's current address posted (sealed, see [TunnelBeacon])
/// so paired phones find it after the tunnel restarts with a new one.
///
/// The board drops posts after some hours, so the address is posted again
/// every [republishEvery] while the tunnel stays up. A failed post is tried
/// again after [retryAfter].
class TunnelBeaconPublisher {
  TunnelBeaconPublisher({
    required this.secret,
    required this.board,
    required this.log,
    this.republishEvery = const Duration(hours: 4),
    this.retryAfter = const Duration(minutes: 1),
  });

  /// The Host access token; phones derive the same topic and key from it.
  final String secret;
  final BeaconBoard board;
  final HostLog log;
  final Duration republishEvery;
  final Duration retryAfter;

  Uri? _address;
  Timer? _timer;
  int _generation = 0;

  /// The address last posted successfully, for tests and status.
  Uri? lastPublished;

  /// Call with the tunnel's new `wss://` address, or `null` when it stops.
  void addressChanged(Uri? address) {
    if (address == _address) return;
    _address = address;
    _timer?.cancel();
    _timer = null;
    _generation++;
    if (address != null) unawaited(_publish(_generation));
  }

  void stop() => addressChanged(null);

  Future<void> _publish(int generation) async {
    final address = _address;
    if (address == null || generation != _generation) return;
    var next = republishEvery;
    try {
      await board.publish(
        TunnelBeacon.topic(secret),
        TunnelBeacon.seal(address, secret),
      );
      lastPublished = address;
      log.info('remote', 'tunnel address posted for paired phones');
    } catch (e) {
      next = retryAfter;
      log.warn('remote', 'could not post the tunnel address: $e');
    }
    if (generation != _generation) return;
    _timer = Timer(next, () => unawaited(_publish(generation)));
  }
}
