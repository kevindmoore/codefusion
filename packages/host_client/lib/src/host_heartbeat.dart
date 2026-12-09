import 'dart:async';

/// Watches one connection for signs of life and reports it dead.
///
/// Any frame the Host sends counts as life, so a busy connection (a turn
/// streaming its reply) is never pinged at all. A quiet one is pinged every
/// [interval]; it is only dead after [misses] pings in a row went
/// unanswered for [timeout] each with nothing else arriving meanwhile. One
/// slow answer (a Host busy starting a turn, a phone between networks for a
/// moment) used to drop a working connection.
class HostHeartbeat {
  HostHeartbeat({
    required this.ping,
    required this.onDead,
    required this.interval,
    required this.timeout,
    this.misses = 2,
  });

  /// Sends one ping and completes when the Host answers.
  final Future<void> Function() ping;

  /// Called once when the connection is judged dead.
  final void Function() onDead;

  /// How often a quiet connection is pinged; `null` never pings on its own.
  final Duration? interval;
  final Duration timeout;
  final int misses;

  Timer? _timer;
  bool _beating = false;
  bool _dead = false;
  int _missed = 0;
  DateTime _lastInbound = DateTime.now();

  void start() {
    final every = interval;
    if (every == null) return;
    _timer = Timer.periodic(every, (_) => unawaited(_beat()));
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// A frame arrived from the Host.
  void sawTraffic() {
    _lastInbound = DateTime.now();
    _missed = 0;
  }

  bool _heardSince(DateTime t) => _lastInbound.isAfter(t);

  Future<void> _beat() async {
    if (_beating || _dead) return;
    final every = interval;
    if (every != null && _heardSince(DateTime.now().subtract(every))) {
      return;
    }
    _beating = true;
    try {
      if (await _answers(timeout)) {
        _missed = 0;
      } else if (++_missed >= misses) {
        _die();
      }
    } catch (_) {
      // Closed meanwhile; the close handler has reported it.
    } finally {
      _beating = false;
    }
  }

  /// Pings once, e.g. when the app returns from the background (timers do
  /// not run while a phone sleeps). Reports the connection dead when no
  /// frame at all arrives within [within]. True when it is alive.
  Future<bool> check(Duration within) async {
    if (_dead) return false;
    try {
      if (await _answers(within)) return true;
    } catch (_) {
      return false;
    }
    _die();
    return false;
  }

  /// Whether the Host answered a ping, or sent anything else, in [within].
  /// Other errors (the socket closed meanwhile) are rethrown.
  Future<bool> _answers(Duration within) async {
    final sent = DateTime.now();
    try {
      await ping().timeout(within);
      return true;
    } on TimeoutException {
      return _heardSince(sent);
    }
  }

  void _die() {
    if (_dead) return;
    _dead = true;
    stop();
    onDead();
  }
}
