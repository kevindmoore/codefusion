/// Unsent text and attachments keyed by conversation id.
///
/// Lives on the workspace store rather than inside `ConversationPanel` state
/// so drafts survive panel unmounts (switching chats, changing tabs,
/// maximizing, or moving between desktop and mobile layouts).
class ConversationDrafts {
  final _texts = <String, String>{};
  final _attachments = <String, List<String>>{};

  String textFor(String conversationId) => _texts[conversationId] ?? '';

  void setText(String conversationId, String text) {
    if (text.isEmpty) {
      _texts.remove(conversationId);
    } else {
      _texts[conversationId] = text;
    }
  }

  List<String> attachmentsFor(String conversationId) =>
      List.unmodifiable(_attachments[conversationId] ?? const <String>[]);

  void addAttachment(String conversationId, String path) {
    final list = _attachments.putIfAbsent(conversationId, () => <String>[]);
    if (!list.contains(path)) list.add(path);
  }

  void removeAttachment(String conversationId, String path) {
    final list = _attachments[conversationId];
    if (list == null) return;
    list.remove(path);
    if (list.isEmpty) _attachments.remove(conversationId);
  }

  void clearAttachments(String conversationId) {
    _attachments.remove(conversationId);
  }

  /// Drops any unsent text or attachments for a deleted conversation.
  void forget(String conversationId) {
    _texts.remove(conversationId);
    _attachments.remove(conversationId);
  }
}
