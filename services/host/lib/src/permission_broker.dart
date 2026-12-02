import 'dart:async';

class PermissionBroker {
  final Map<String, Completer<bool>> _pending = {};

  Future<bool> requestApproval(String requestId) {
    final completer = Completer<bool>();
    _pending[requestId] = completer;
    return completer.future;
  }

  bool resolve(String requestId, bool approved) {
    final completer = _pending.remove(requestId);
    if (completer == null || completer.isCompleted) return false;
    completer.complete(approved);
    return true;
  }

  void cancelAll() {
    for (final c in _pending.values) {
      if (!c.isCompleted) c.complete(false);
    }
    _pending.clear();
  }
}
