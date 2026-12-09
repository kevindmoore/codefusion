import 'dart:async';

import 'package:codefusion/features/home/state/queued_message.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';

/// Messages typed while a turn is still running, or while the Host is out
/// of reach. They wait, in order, and the next one is sent as soon as the
/// turn finishes or the connection is back.
extension WorkspaceMessageQueue on WorkspaceStore {
  /// The texts waiting in [conversationId]'s queue, oldest first.
  List<String> queuedMessages(String conversationId) => [
    for (final m in _queue(conversationId)) m.text,
  ];

  /// Queues [text] behind the running turn. With nothing running it is just
  /// sent, since there is nothing to wait for.
  Future<void> queueMessage(String conversationId, String text) async {
    if (!_isWorking(conversationId) && client.isConnected) {
      return deliverMessage(conversationId, text);
    }
    enqueueMessage(conversationId, text);
  }

  /// Puts [text] at the end of [conversationId]'s queue.
  void enqueueMessage(String conversationId, String text) {
    queuedMessagesByConversation.value = {
      ...queuedMessagesByConversation.value,
      conversationId: [..._queue(conversationId), QueuedMessage(text)],
    };
  }

  void removeQueuedMessage(String conversationId, int index) {
    final list = [..._queue(conversationId)];
    if (index < 0 || index >= list.length) return;
    list.removeAt(index);
    _setQueue(conversationId, list);
  }

  /// Sends the oldest queued message, if any. Called when a turn completes
  /// and after a (re)connect. The message leaves the queue only once the
  /// Host has taken it; if sending fails it stays first in line. It keeps
  /// its id across tries: when the connection dropped after the Host took
  /// it but before the answer came back, the Host sees the id again and
  /// does not run the message twice.
  Future<void> sendNextQueued(String conversationId) async {
    if (!client.isConnected || sendingQueued.contains(conversationId)) return;
    final list = _queue(conversationId);
    if (list.isEmpty) return;
    final next = list.first;
    sendingQueued.add(conversationId);
    try {
      await deliverMessage(conversationId, next.text, clientMessageId: next.id);
      _setQueue(conversationId, [
        for (final m in _queue(conversationId))
          if (!identical(m, next)) m,
      ]);
    } catch (_) {
      // Still queued; the next completion or reconnect tries again.
    } finally {
      sendingQueued.remove(conversationId);
    }
  }

  /// After a (re)connect: a turn that finished while the connection was
  /// down sent no completion here, and messages typed offline are waiting,
  /// so every conversation with nothing running sends its next message.
  void drainIdleQueues() {
    for (final cid in queuedMessagesByConversation.value.keys.toList()) {
      if (!isConversationBusy(cid)) unawaited(sendNextQueued(cid));
    }
  }

  List<QueuedMessage> _queue(String conversationId) =>
      queuedMessagesByConversation.value[conversationId] ?? const [];

  bool _isWorking(String conversationId) =>
      conversationById(conversationId)?.status == ConversationStatus.working;

  void _setQueue(String conversationId, List<QueuedMessage> list) {
    final next = {...queuedMessagesByConversation.value};
    if (list.isEmpty) {
      next.remove(conversationId);
    } else {
      next[conversationId] = list;
    }
    queuedMessagesByConversation.value = next;
  }
}
