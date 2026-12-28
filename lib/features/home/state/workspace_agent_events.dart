import 'dart:async';
import 'dart:convert';

import 'package:codefusion/features/home/state/workspace_message_queue.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';

extension WorkspaceAgentEvents on WorkspaceStore {
  void patchConversation(
    String cid, {
    String? nativeSessionId,
    ConversationStatus? status,
  }) {
    conversationsByProject.value = {
      for (final entry in conversationsByProject.value.entries)
        entry.key: [
          for (final c in entry.value)
            if (c.id == cid)
              c.copyWith(
                nativeSessionId: nativeSessionId ?? c.nativeSessionId,
                status: status ?? c.status,
              )
            else
              c,
        ],
    };
  }

  void handleAgentDelta(Map<String, Object?> payload) {
    final cid = payload['conversationId'] as String?;
    if (cid == null) return;

    final statusName = payload['status'] as String?;
    final done = payload['done'] == true;
    final nextStatus = statusName != null
        ? ConversationStatus.values
              .where((s) => s.name == statusName)
              .firstOrNull
        : (done ? ConversationStatus.completed : null);
    final nativeSessionId = payload['nativeSessionId'] as String?;
    if (nativeSessionId != null || nextStatus != null) {
      patchConversation(
        cid,
        nativeSessionId: nativeSessionId,
        status: nextStatus,
      );
    }
    if (nextStatus == ConversationStatus.working) {
      final updated = Map<String, List<GitChangedFile>>.from(
        turnChangedFilesByConversation.value,
      )..remove(cid);
      turnChangedFilesByConversation.value = updated;
    }
    final rawTurnFiles = payload['turnChangedFiles'];
    if (rawTurnFiles is List) {
      final parsed = rawTurnFiles
          .whereType<Map>()
          .map((m) => GitChangedFile.fromJson(m.cast<String, Object?>()))
          .toList();
      // An empty list is an answer too: this turn changed no files. Only a
      // missing list means the Host could not tell.
      turnChangedFilesByConversation.value = {
        ...turnChangedFilesByConversation.value,
        cid: parsed,
      };
    }
    // A finished turn may have changed files; the project-folder watcher is
    // not guaranteed to see them (sandboxed desktop, mobile clients).
    if (done) unawaited(refreshChangedFiles());
    // The watcher can't see the Host's folder from a phone; a turn's end is
    // when an agent's new files are worth listing.
    if (done) fileTreeRevision.value++;
    // The agent worked past this turn's tool errors; they stay in host.log.
    if (done && nextStatus == ConversationStatus.completed) {
      _dropErrors(cid, (e) => e.kind == ConversationErrorKind.tool);
      // Next queued message goes out now that this turn is over. A failed
      // or cancelled turn leaves the queue for the user to sort out.
      unawaited(sendNextQueued(cid));
      // The Host says `completed` only when it has nothing else waiting; a
      // message typed here and still queued is the next turn, so the agent
      // is not finished yet.
      if (queuedMessages(cid).isEmpty) {
        if (beepWhenDone.value) playDoneSound();
        final notif = notifications;
        if (notif != null) {
          final title = _conversationTitle(cid);
          unawaited(
            notif.notifyTurnCompleted(conversationId: cid, title: title),
          );
        }
      }
    }
    if (nativeSessionId != null) return;

    if (payload['role'] == 'user') {
      final text = payload['text'] as String? ?? '';
      if (text.isEmpty) return;
      final current = messagesByConversation.value[cid] ?? const <ChatEntry>[];
      // The sending client already appended this bubble optimistically; skip
      // duplicates while still showing messages sent from another client.
      final alreadyShown = current.reversed
          .take(3)
          .any((e) => e.role == 'user' && e.text == text);
      if (alreadyShown) return;
      messagesByConversation.value = {
        ...messagesByConversation.value,
        cid: [
          ...current,
          ChatEntry(
            id:
                (payload['id'] as String?) ??
                'user-${DateTime.now().microsecondsSinceEpoch}',
            role: 'user',
            text: text,
          ),
        ],
      };
      return;
    }

    if (payload['role'] == 'routing') {
      final current = messagesByConversation.value[cid] ?? const <ChatEntry>[];
      messagesByConversation.value = {
        ...messagesByConversation.value,
        cid: [
          ...current,
          ChatEntry(
            id: 'route-${DateTime.now().microsecondsSinceEpoch}',
            role: 'routing',
            text: payload['text'] as String? ?? '',
          ),
        ],
      };
      return;
    }

    final toolName = payload['toolName'] as String?;
    if (toolName != null) {
      final current = messagesByConversation.value[cid] ?? const <ChatEntry>[];
      messagesByConversation.value = {
        ...messagesByConversation.value,
        cid: [
          ...current,
          ChatEntry(
            id: 'tool-${DateTime.now().microsecondsSinceEpoch}',
            role: 'tool',
            text: 'Used tool: $toolName',
            toolDetails: payload['toolInput'] as String?,
          ),
        ],
      };
      return;
    }

    final text = payload['text'] as String? ?? '';
    if (text.isEmpty && !done) return;
    final current = [
      ...(messagesByConversation.value[cid] ?? const <ChatEntry>[]),
    ];

    if (current.isNotEmpty &&
        current.last.isStreaming &&
        current.last.role == 'assistant') {
      final last = current.last;
      current[current.length - 1] = ChatEntry(
        id: last.id,
        role: 'assistant',
        text: '${last.text}$text',
        toolDetails: last.toolDetails,
        isStreaming: !done,
      );
    } else if (text.isNotEmpty) {
      current.add(
        ChatEntry(
          id: 'msg-${DateTime.now().microsecondsSinceEpoch}',
          role: 'assistant',
          text: text,
          isStreaming: !done,
        ),
      );
    }
    // The turn's own list, under its reply, as the Host saves it.
    if (done && rawTurnFiles is List && rawTurnFiles.isNotEmpty) {
      final details = jsonEncode(rawTurnFiles);
      final known = current.reversed
          .takeWhile((e) => e.role != 'user')
          .any((e) => e.role == 'files' && e.toolDetails == details);
      if (!known) {
        current.add(
          ChatEntry(
            id: 'files-${DateTime.now().microsecondsSinceEpoch}',
            role: 'files',
            text: rawTurnFiles.length == 1
                ? 'Changed 1 file'
                : 'Changed ${rawTurnFiles.length} files',
            toolDetails: details,
          ),
        );
      }
    }

    messagesByConversation.value = {
      ...messagesByConversation.value,
      cid: current,
    };
  }

  void handleAgentError(Map<String, Object?> payload) {
    final cid = payload['conversationId'] as String?;
    final message = (payload['message'] as String?)?.trim();
    if (cid == null || message == null || message.isEmpty) return;

    final now = DateTime.now().toUtc();
    final id =
        (payload['id'] as String?) ?? 'err-${now.microsecondsSinceEpoch}';
    final createdAt =
        DateTime.tryParse(payload['createdAt'] as String? ?? '') ?? now;
    final current =
        errorsByConversation.value[cid] ?? const <ConversationError>[];
    if (current.any((e) => e.id == id)) return;

    errorsByConversation.value = {
      ...errorsByConversation.value,
      cid: [
        ...current,
        ConversationError(
          id: id,
          conversationId: cid,
          title: (payload['title'] as String?) ?? 'Execution error',
          message: message,
          toolName: payload['toolName'] as String?,
          toolInput: payload['toolInput'] as String?,
          kind: switch (payload['kind']) {
            'tool' => ConversationErrorKind.tool,
            'turn' => ConversationErrorKind.turn,
            // Hosts before 2026-12-04 send no kind.
            _ =>
              payload['toolName'] != null
                  ? ConversationErrorKind.tool
                  : ConversationErrorKind.turn,
          },
          createdAt: createdAt,
        ),
      ],
    };
  }

  /// Runs the failed turn again with the user's last message. If Claude lost
  /// the session it was resuming, the retry starts a new one.
  Future<void> retryFailedTurn(ConversationError error) async {
    final cid = error.conversationId;
    final last = (messagesByConversation.value[cid] ?? const <ChatEntry>[])
        .lastWhere(
          (e) => e.role == 'user',
          orElse: () => const ChatEntry(id: '', role: 'user', text: ''),
        );
    if (last.text.trim().isEmpty) return;
    _dropErrors(cid, (e) => e.kind == ConversationErrorKind.turn);
    if (error.isLostSession) {
      final conv = conversationById(cid);
      if (conv != null) {
        await updateConversation(conv.copyWith(nativeSessionId: null));
      }
    }
    await sendMessage(cid, last.text);
  }

  void _dropErrors(String cid, bool Function(ConversationError) test) {
    final current = errorsByConversation.value[cid];
    if (current == null || !current.any(test)) return;
    final next = current.where((e) => !test(e)).toList();
    final updated = Map<String, List<ConversationError>>.from(
      errorsByConversation.value,
    );
    if (next.isEmpty) {
      updated.remove(cid);
    } else {
      updated[cid] = next;
    }
    errorsByConversation.value = updated;
  }

  void dismissConversationError(String conversationId, String errorId) {
    final current =
        errorsByConversation.value[conversationId] ??
        const <ConversationError>[];
    final next = current.where((e) => e.id != errorId).toList();
    final updated = Map<String, List<ConversationError>>.from(
      errorsByConversation.value,
    );
    if (next.isEmpty) {
      updated.remove(conversationId);
    } else {
      updated[conversationId] = next;
    }
    errorsByConversation.value = updated;
  }

  void clearConversationErrors(String conversationId) {
    if (!errorsByConversation.value.containsKey(conversationId)) return;
    final updated = Map<String, List<ConversationError>>.from(
      errorsByConversation.value,
    )..remove(conversationId);
    errorsByConversation.value = updated;
  }

  Future<void> respondToPermission(
    String requestId,
    bool approved, {
    PermissionRemember remember = PermissionRemember.none,
    List<String> rules = const [],
    Map<String, String> answers = const {},
  }) async {
    pendingPermissions.value = pendingPermissions.value
        .where((p) => p.requestId != requestId)
        .toList();
    if (client.isConnected) {
      await client.respondToPermission(
        requestId,
        approved,
        remember: remember,
        rules: rules,
        answers: answers,
      );
    }
  }

  /// Turns danger mode on or off for one project, all its chats included.
  Future<void> setDangerMode(String projectId, bool enabled) async {
    await dangerProjects.set(projectId, enabled: enabled);
    if (enabled) {
      // Questions and `rm -rf` stay with the user when auto-approve is
      // turned on.
      final matching = pendingPermissions.value
          .where((p) => inDangerMode(p.conversationId) && !p.needsUser)
          .toList();
      for (final perm in matching) {
        await respondToPermission(perm.requestId, true);
      }
    }
  }

  String _conversationTitle(String conversationId) {
    for (final list in conversationsByProject.value.values) {
      for (final c in list) {
        if (c.id == conversationId) return c.title;
      }
    }
    return '';
  }
}
