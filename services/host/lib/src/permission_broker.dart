import 'dart:async';

import 'package:core/core.dart';

/// The user's answer to one permission prompt.
typedef PermissionResponse = ({
  bool approved,
  PermissionRemember remember,
  List<String> rules,
});

class PermissionBroker {
  final Map<String, Completer<PermissionResponse>> _pending = {};

  Future<PermissionResponse> requestApproval(String requestId) {
    final completer = Completer<PermissionResponse>();
    _pending[requestId] = completer;
    return completer.future;
  }

  bool resolve(
    String requestId,
    bool approved, {
    PermissionRemember remember = PermissionRemember.none,
    List<String> rules = const [],
  }) {
    final completer = _pending.remove(requestId);
    if (completer == null || completer.isCompleted) return false;
    completer.complete((approved: approved, remember: remember, rules: rules));
    return true;
  }

  void cancelAll() {
    for (final c in _pending.values) {
      if (!c.isCompleted) {
        c.complete((
          approved: false,
          remember: PermissionRemember.none,
          rules: const <String>[],
        ));
      }
    }
    _pending.clear();
  }
}
