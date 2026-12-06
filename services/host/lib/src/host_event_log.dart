import 'package:core/core.dart';

/// Numbers the Host's events and keeps the recent ones for `events.resume`;
/// bounded so a long-running Host (runner logs, agent deltas) does not grow
/// without limit.
class HostEventLog {
  static const maxEvents = 2000;

  final List<HostEnvelope> _events = [];
  int _nextSeq = 1;

  /// Builds the next event envelope; a [resumable] one is kept for replay.
  HostEnvelope next(
    String method,
    Map<String, Object?> payload, {
    required bool resumable,
  }) {
    final env = HostEnvelope(
      type: HostEnvelopeType.event,
      method: method,
      seq: _nextSeq++,
      payload: payload,
    );
    if (resumable) {
      _events.add(env);
      if (_events.length > maxEvents) {
        _events.removeRange(0, _events.length - maxEvents);
      }
    }
    return env;
  }

  /// Kept events after [afterSeq], oldest first.
  List<HostEnvelope> since(int afterSeq) =>
      _events.where((e) => (e.seq ?? 0) > afterSeq).toList();
}
