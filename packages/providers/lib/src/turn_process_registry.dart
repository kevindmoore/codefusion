import 'dart:io';

import 'package:core/io.dart';

/// Tracks the provider process running each conversation's turn, so a Stop
/// always stops it: also when it arrives before the process has started,
/// and so the adapter can tell a user's Stop from a crash.
class TurnProcessRegistry {
  final _running = <String, Process>{};
  final _cancelled = <String>{};

  /// Call when a turn starts, before any `await`: forgets an earlier Stop.
  void begin(String conversationId) => _cancelled.remove(conversationId);

  /// Records [process] for [conversationId]. If Stop was pressed while it
  /// was starting, it is killed at once.
  void attach(String conversationId, Process process) {
    _running[conversationId] = process;
    if (_cancelled.contains(conversationId)) ProcessStopper.stop(process);
  }

  /// The running process, if any.
  Process? processFor(String conversationId) => _running[conversationId];

  /// Whether the user stopped the current turn.
  bool wasCancelled(String conversationId) =>
      _cancelled.contains(conversationId);

  /// Forgets the process once it has exited.
  void detach(String conversationId, Process process) {
    if (identical(_running[conversationId], process)) {
      _running.remove(conversationId);
    }
  }

  /// Stops the turn: kills its process, or marks it so [attach] does.
  void cancel(String conversationId) {
    _cancelled.add(conversationId);
    final process = _running.remove(conversationId);
    // On Windows this also ends what the agent started (its shell
    // commands), which outlive it there otherwise.
    if (process != null) ProcessStopper.stop(process);
  }
}
