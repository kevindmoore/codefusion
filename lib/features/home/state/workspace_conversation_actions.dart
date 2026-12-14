import 'package:codefusion/features/home/state/workspace_message_queue.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/home/state/workspace_sync_events.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

/// A turn is under way in a conversation with one of these statuses.
const busyConversationStatuses = {
  ConversationStatus.working,
  ConversationStatus.waitingForPermission,
  ConversationStatus.waitingForInput,
};

/// Sending, editing and removing conversations.
extension WorkspaceConversationActions on WorkspaceStore {
  /// The conversation with [id] in any project, selected or not.
  Conversation? conversationById(String id) {
    for (final list in conversationsByProject.value.values) {
      for (final c in list) {
        if (c.id == id) return c;
      }
    }
    return null;
  }

  /// The folder [conv]'s turns run in: its worktree, else its project's.
  String? workingDirectoryOf(Conversation conv) =>
      conv.worktreePath ?? projectById(conv.projectId)?.rootPath;

  /// The slash commands [conv]'s provider offers in its folder; empty when
  /// the Host is not connected or can't say.
  Future<List<SlashCommand>> slashCommandsFor(Conversation conv) async {
    final dir = workingDirectoryOf(conv);
    if (dir == null || !client.isConnected) return const [];
    try {
      return await client.listProviderCommands(conv.provider, dir);
    } catch (_) {
      return const [];
    }
  }

  Project? projectById(String? id) {
    if (id == null) return null;
    for (final p in projects.value) {
      if (p.id == id) return p;
    }
    return null;
  }

  bool isConversationBusy(String conversationId) => busyConversationStatuses
      .contains(conversationById(conversationId)?.status);

  Future<void> updateConversation(Conversation updated) async {
    final saved = client.isConnected
        ? await client.updateConversation(updated)
        : updated;
    upsertConversation(saved);
  }

  Future<void> deleteConversation(
    String projectId,
    String conversationId,
  ) async {
    if (client.isConnected) {
      await client.deleteConversation(conversationId);
    }
    removeConversation(conversationId);
  }

  /// Sends [text] in [conversationId] ("Send" / "Send now"). If a turn is
  /// running, the Host stops it and runs [text] next. Without a connection
  /// it waits in the conversation's queue and goes out once the Host is back.
  Future<void> sendMessage(String conversationId, String text) async {
    if (!client.isConnected) {
      enqueueMessage(conversationId, text);
      return;
    }
    await deliverMessage(conversationId, text, interrupt: true);
  }

  /// Sends [text] now with [conversationId]'s own provider, model, session
  /// and folder, whichever chat is on screen (a queue drains in the
  /// background). Throws when it can't be sent; the message bubble is taken
  /// back out then, so nothing looks sent that wasn't. [clientMessageId]
  /// (a queued message's id) lets the Host ignore a resend it already took.
  /// [interrupt] ("Send now") stops a running turn instead of waiting for it.
  Future<void> deliverMessage(
    String conversationId,
    String text, {
    String? clientMessageId,
    bool interrupt = false,
  }) async {
    if (!client.isConnected) {
      throw StateError('Not connected to the Host');
    }
    final bubble = ChatEntry(
      id: 'user-${DateTime.now().microsecondsSinceEpoch}',
      role: 'user',
      text: text,
    );
    messagesByConversation.value = {
      ...messagesByConversation.value,
      conversationId: [
        ...(messagesByConversation.value[conversationId] ?? const []),
        bubble,
      ],
    };
    var conv = conversationById(conversationId);
    final previousStatus = conv?.status;
    patchConversation(conversationId, status: ConversationStatus.working);
    try {
      if (conv != null && conv.title == 'New Conversation') {
        final autoTitle = text.length > 42
            ? '${text.substring(0, 42)}...'
            : text;
        conv = conv.copyWith(title: autoTitle);
        await updateConversation(conv);
      }
      final proj = projectById(conv?.projectId);
      await client.sendMessage(
        conversationId,
        text,
        executeProvider: true,
        provider: conv?.provider,
        workingDirectory: conv?.worktreePath ?? proj?.rootPath,
        nativeSessionId: conv?.nativeSessionId,
        model: conv?.model,
        effort: conv?.effort,
        clientMessageId: clientMessageId,
        interrupt: interrupt,
      );
    } catch (_) {
      messagesByConversation.value = {
        ...messagesByConversation.value,
        conversationId: [
          for (final e
              in messagesByConversation.value[conversationId] ?? const [])
            if (!identical(e, bubble)) e,
        ],
      };
      if (previousStatus != null) {
        patchConversation(conversationId, status: previousStatus);
      }
      rethrow;
    }
  }

  Future<void> switchProvider(
    Conversation conv,
    ProviderKind toProvider,
  ) async {
    if (conv.provider == toProvider) return;
    final entries =
        messagesByConversation.value[conv.id] ?? const <ChatEntry>[];
    final recent = ChatEntry.handoffLines(entries);

    Conversation updated;
    if (client.isConnected) {
      final res = await client.switchProvider(
        conversation: conv,
        toProvider: toProvider,
        recentMessages: recent,
      );
      updated = res.conversation;
    } else {
      updated = conv.copyWith(
        provider: toProvider,
        nativeSessionId: null,
        updatedAt: DateTime.now().toUtc(),
      );
    }
    await updateConversation(updated);
    await refreshModelsFor(toProvider);
  }

  Future<void> cancelActiveTurn(Conversation conv) async {
    if (client.isConnected) {
      await client.cancelAgent(conv.id, conv.provider);
    }
    // Status is Host-owned; the killed turn reports its own end. Show the
    // stop right away here.
    patchConversation(conv.id, status: ConversationStatus.idle);
  }
}

/// The transcript to show for a conversation whose turn is still running,
/// given what is on screen ([local]) and what the Host has saved ([saved]).
///
/// The Host saves user messages and tool calls as they happen but the
/// agent's text only when the turn ends, so taking the saved history alone
/// cut the reply short. Everything up to the turn's message comes from the
/// Host; within the running turn, saved entries are matched to local ones
/// in order, agent text the Host has not saved yet is kept where it was, and
/// so is everything after the last saved entry.
///
/// The running turn starts at the first user message after the last saved
/// reply, not at the last user message: one sent with "Send now" mid-turn
/// is saved by the Host at once, and anchoring on it dropped the running
/// reply above it.
List<ChatEntry> mergeLiveTranscript(
  List<ChatEntry> local,
  List<ChatEntry> saved,
) {
  final lastReply = saved.lastIndexWhere((e) => e.role == 'assistant');
  final firstOpen = saved.indexWhere((e) => e.role == 'user', lastReply + 1);
  final savedTurn = firstOpen >= 0
      ? firstOpen
      : saved.lastIndexWhere((e) => e.role == 'user');
  final localTurn = savedTurn < 0
      ? -1
      : local.lastIndexWhere(
          (e) => e.role == 'user' && e.text == saved[savedTurn].text,
        );
  if (localTurn < 0) {
    // This client never saw the turn start; keep at least the live reply.
    return [...saved, ...local.where((e) => e.isStreaming)];
  }
  return [
    ...saved.sublist(0, savedTurn + 1),
    ..._alignTurn(local.sublist(localTurn + 1), saved.sublist(savedTurn + 1)),
  ];
}

List<ChatEntry> _alignTurn(List<ChatEntry> local, List<ChatEntry> saved) {
  bool same(ChatEntry a, ChatEntry b) =>
      a.id == b.id ||
      (a.role == b.role && a.text == b.text && a.toolDetails == b.toolDetails);
  bool unsaved(ChatEntry e) => e.role == 'assistant' || e.role == 'routing';

  final merged = <ChatEntry>[];
  var next = 0;
  for (final s in saved) {
    var match = -1;
    for (var k = next; k < local.length; k++) {
      if (same(local[k], s)) {
        match = k;
        break;
      }
    }
    if (match >= 0) {
      merged.addAll(local.sublist(next, match).where(unsaved));
      next = match + 1;
    }
    merged.add(s);
  }
  merged.addAll(local.sublist(next));
  return merged;
}
