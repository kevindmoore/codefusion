import 'dart:async';

import 'package:core/core.dart';

/// The user's answer to one permission prompt.
typedef PermissionResponse = ({
  bool approved,
  PermissionRemember remember,
  List<String> rules,
});

const PermissionResponse _denied = (
  approved: false,
  remember: PermissionRemember.none,
  rules: <String>[],
);

class PermissionBroker {
  final Map<String, Completer<PermissionResponse>> _pending = {};

  /// Questions the agent put to the user, waiting for answers.
  final Map<String, Completer<Map<String, String>?>> _questions = {};

  /// Which conversation each request belongs to, so Stop can deny that
  /// conversation's prompts.
  final Map<String, String> _owners = {};

  /// Requests whose conversation was stopped before the prompt was shown.
  final Set<String> _stopped = {};

  /// What each prompt showing to the user said, for clients that connect
  /// after it was sent.
  final Map<String, Map<String, Object?>> _shown = {};

  /// Records [payload] as showing until [hide].
  void show(String requestId, Map<String, Object?> payload) =>
      _shown[requestId] = payload;

  void hide(String requestId) => _shown.remove(requestId);

  /// The prompts waiting for the user, oldest first.
  List<Map<String, Object?>> get shown => _shown.values.toList();

  Future<PermissionResponse> requestApproval(String requestId) {
    if (_stopped.remove(requestId)) return Future.value(_denied);
    final completer = Completer<PermissionResponse>();
    _pending[requestId] = completer;
    return completer.future;
  }

  /// Waits for the user's answers to a question: each question's text to the
  /// answer chosen, or `null` when the user declined (or Stop was pressed).
  Future<Map<String, String>?> requestAnswers(String requestId) {
    if (_stopped.remove(requestId)) return Future.value();
    final completer = Completer<Map<String, String>?>();
    _questions[requestId] = completer;
    return completer.future;
  }

  /// Ties [requestId] to [conversationId] until [unbind].
  void bind(String requestId, String conversationId) =>
      _owners[requestId] = conversationId;

  void unbind(String requestId) {
    _owners.remove(requestId);
    _stopped.remove(requestId);
  }

  /// Denies every prompt of [conversationId], shown or about to be (Stop).
  /// Returns how many were waiting for the user.
  int cancelConversation(String conversationId) {
    var denied = 0;
    for (final MapEntry(key: id, value: owner) in _owners.entries) {
      if (owner != conversationId) continue;
      final completer = _pending.remove(id);
      final question = _questions.remove(id);
      if (completer == null && question == null) {
        _stopped.add(id);
      } else {
        if (completer != null && !completer.isCompleted) {
          completer.complete(_denied);
          denied++;
        }
        if (question != null && !question.isCompleted) {
          question.complete(null);
          denied++;
        }
      }
    }
    return denied;
  }

  /// Delivers the user's answer. For a question, [answers] are what the user
  /// chose and [approved] without any means "declined".
  bool resolve(
    String requestId,
    bool approved, {
    PermissionRemember remember = PermissionRemember.none,
    List<String> rules = const [],
    Map<String, String> answers = const {},
  }) {
    final question = _questions.remove(requestId);
    if (question != null) {
      if (question.isCompleted) return false;
      question.complete(approved && answers.isNotEmpty ? answers : null);
      return true;
    }
    final completer = _pending.remove(requestId);
    if (completer == null || completer.isCompleted) return false;
    completer.complete((approved: approved, remember: remember, rules: rules));
    return true;
  }

  void cancelAll() {
    for (final c in _pending.values) {
      if (!c.isCompleted) c.complete(_denied);
    }
    _pending.clear();
    for (final q in _questions.values) {
      if (!q.isCompleted) q.complete(null);
    }
    _questions.clear();
  }
}
