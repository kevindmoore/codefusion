import 'package:core/core.dart';

/// Keeps each conversation to one running turn.
///
/// A message sent while a turn is still running used to start a second
/// provider process in the same conversation. The two shared one session and
/// one working folder, and whichever finished first marked the conversation
/// `completed` while the other was still working. Now the later message waits
/// and runs when the turn ahead of it ends.
///
/// It also remembers a Stop pressed while a turn is still being set up
/// (routing, git baseline, context), when there is no provider process to
/// kill yet, and which provider the Host actually chose for the turn.
class ConversationTurnQueue {
  final _busy = <String>{};
  final _waiting = <String, List<Map<String, Object?>>>{};
  final _cancelled = <String>{};
  final _provider = <String, ProviderKind>{};

  /// Whether a turn is running or about to start for [conversationId].
  bool isBusy(String conversationId) => _busy.contains(conversationId);

  /// Messages waiting behind the running turn.
  int waitingCount(String conversationId) =>
      _waiting[conversationId]?.length ?? 0;

  /// Marks [conversationId] as running a turn.
  void markBusy(String conversationId) {
    _busy.add(conversationId);
    _cancelled.remove(conversationId);
  }

  /// Makes [conversationId] free again. Call when no waiting turn remains.
  void markIdle(String conversationId) {
    _busy.remove(conversationId);
    _cancelled.remove(conversationId);
    _provider.remove(conversationId);
  }

  /// Records the provider the Host chose for the running turn (under Auto
  /// it may differ from the one the app sent).
  void setProvider(String conversationId, ProviderKind provider) =>
      _provider[conversationId] = provider;

  /// The provider running [conversationId]'s turn, if it is known yet.
  ProviderKind? providerFor(String conversationId) => _provider[conversationId];

  /// Stops the running turn: drops waiting messages and marks the turn so it
  /// does not start if it is still being set up. Returns the provider the
  /// turn runs on, if known.
  ProviderKind? requestCancel(String conversationId) {
    clearWaiting(conversationId);
    if (_busy.contains(conversationId)) _cancelled.add(conversationId);
    return _provider[conversationId];
  }

  /// Whether Stop was pressed for the current turn.
  bool isCancelled(String conversationId) =>
      _cancelled.contains(conversationId);

  /// Holds [payload] (a `conversation.send` request) until the running turn
  /// ends. Returns how many turns now wait, including this one.
  int enqueue(String conversationId, Map<String, Object?> payload) {
    final list = _waiting.putIfAbsent(conversationId, () => []);
    list.add(payload);
    return list.length;
  }

  /// Removes and returns the next waiting request, or `null` if none.
  Map<String, Object?>? takeNext(String conversationId) {
    final list = _waiting[conversationId];
    if (list == null || list.isEmpty) return null;
    final next = list.removeAt(0);
    if (list.isEmpty) _waiting.remove(conversationId);
    // A message sent after a Stop is a new turn.
    _cancelled.remove(conversationId);
    _provider.remove(conversationId);
    return next;
  }

  /// Drops every waiting request, for when the user cancels. Returns how many
  /// were dropped.
  int clearWaiting(String conversationId) =>
      _waiting.remove(conversationId)?.length ?? 0;
}
