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
      if (parsed.isNotEmpty) {
        turnChangedFilesByConversation.value = {
          ...turnChangedFilesByConversation.value,
          cid: parsed,
        };
      }
    }
    if (nativeSessionId != null) return;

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
          createdAt: createdAt,
        ),
      ],
    };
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
}
