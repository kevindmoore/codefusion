import 'package:codefusion/features/home/state/workspace_store.dart';

/// Bounds how many transcripts the app keeps in memory.
///
/// A long session used to keep every chat ever opened. Now only the
/// selected conversation, conversations with a running turn or queued
/// messages, and the [WorkspaceStore.viewedConversations] most recently
/// opened keep theirs; the rest are dropped and reload from the Host the
/// next time they are selected (see [WorkspaceStore.selectConversation]).
extension WorkspaceTranscriptCache on WorkspaceStore {
  /// Marks [conversationId] as viewed and drops transcripts no longer kept.
  void noteConversationViewed(String conversationId) {
    viewedConversations.touch(conversationId);
    evictStaleTranscripts();
  }

  /// Whether [conversationId]'s transcript stays in memory.
  bool keepsTranscript(String conversationId) =>
      conversationId == selectedConversationId.value ||
      viewedConversations.contains(conversationId) ||
      isConversationBusy(conversationId) ||
      sendingQueued.contains(conversationId) ||
      (queuedMessagesByConversation.value[conversationId]?.isNotEmpty ?? false);

  /// Drops every transcript [keepsTranscript] does not keep.
  void evictStaleTranscripts() {
    final current = messagesByConversation.value;
    if (current.keys.every(keepsTranscript)) return;
    messagesByConversation.value = {
      for (final entry in current.entries)
        if (keepsTranscript(entry.key)) entry.key: entry.value,
    };
  }

  /// Drops [conversationId]'s transcript after the conversation is gone.
  void forgetTranscript(String conversationId) {
    viewedConversations.forget(conversationId);
    if (!messagesByConversation.value.containsKey(conversationId)) return;
    messagesByConversation.value = {
      for (final entry in messagesByConversation.value.entries)
        if (entry.key != conversationId) entry.key: entry.value,
    };
  }
}
