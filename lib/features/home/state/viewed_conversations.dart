/// The conversations the user opened most recently, newest first.
///
/// Transcripts of conversations that fall off this list (and are not
/// selected, running or holding queued messages) are dropped from memory;
/// the Host has them saved and they load again when the chat is reopened.
class ViewedConversations {
  ViewedConversations({this.capacity = defaultCapacity});

  static const defaultCapacity = 20;

  final int capacity;
  final _ids = <String>[];

  /// The remembered ids, most recently viewed first.
  List<String> get ids => List.unmodifiable(_ids);

  /// Records that [conversationId] was just viewed.
  void touch(String conversationId) {
    _ids
      ..remove(conversationId)
      ..insert(0, conversationId);
    if (_ids.length > capacity) _ids.removeRange(capacity, _ids.length);
  }

  /// Forgets [conversationId], e.g. after it was deleted.
  void forget(String conversationId) => _ids.remove(conversationId);

  bool contains(String conversationId) => _ids.contains(conversationId);
}
