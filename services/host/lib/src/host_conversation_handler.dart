import 'package:codefusion_host/src/turn_files_store.dart';
import 'package:core/core.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';

/// Lists, creates, updates and deletes conversations, and switches a
/// conversation to another provider. Sending a message is
/// `HostAgentHandler`'s job.
class HostConversationHandler {
  HostConversationHandler({
    required this.db,
    required this.emitEvent,
    required this.nextId,
    required this.turnFiles,
    this.cancelTurn,
    this.deleteAttachments,
  });

  /// Stops a conversation's running turn (and drops its waiting messages);
  /// called before the conversation is deleted.
  final Future<void> Function(String conversationId)? cancelTurn;

  /// Removes the files attached in a conversation once it is deleted.
  final Future<void> Function(String conversationId)? deleteAttachments;

  static const methods = {
    HostMethods.conversationList,
    HostMethods.conversationCreate,
    HostMethods.conversationUpdate,
    HostMethods.conversationDelete,
    HostMethods.conversationMessages,
    HostMethods.conversationSwitchProvider,
  };

  final CodeFusionDatabase db;
  final void Function(String method, Map<String, Object?> payload) emitEvent;
  final String Function(String prefix) nextId;

  /// Each conversation's last turn files, so they survive restarts.
  final TurnFilesStore turnFiles;

  Future<Map<String, Object?>> handle(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.conversationList:
        final convs = await db.listConversations(
          payload['projectId'] as String,
        );
        return {'conversations': convs.map((c) => c.toJson()).toList()};

      case HostMethods.conversationCreate:
        final now = DateTime.now().toUtc();
        final providerName =
            payload['provider'] as String? ?? ProviderKind.claudeCode.name;
        final provider = ProviderKind.values.byName(providerName);
        final conv = Conversation(
          id: nextId('conv'),
          projectId: payload['projectId'] as String,
          title: payload['title'] as String,
          provider: provider,
          // The app's default model for new chats, if it has one; a Claude
          // chat otherwise starts on Opus rather than the CLI's own default.
          model:
              payload['model'] as String? ??
              (provider == ProviderKind.claudeCode ? 'opus' : null),
          effort: payload['effort'] as String?,
          worktreePath: payload['worktreePath'] as String?,
          createdAt: now,
          updatedAt: now,
        );
        await db.upsertConversation(conv);
        emitEvent(HostMethods.eventConversationUpdated, {
          'conversation': conv.toJson(),
        });
        return {'conversation': conv.toJson()};

      case HostMethods.conversationUpdate:
        final incoming = Conversation.fromJson(
          (payload['conversation'] as Map).cast<String, Object?>(),
        );
        // Turn status belongs to the Host: an app renaming or pinning a
        // conversation may hold a stale copy, and must not mark a running
        // turn done (or a finished one running).
        final stored = await db.getConversation(incoming.id);
        final conv = incoming.copyWith(
          status: stored?.status ?? incoming.status,
          updatedAt: DateTime.now().toUtc(),
        );
        await db.upsertConversation(conv);
        emitEvent(HostMethods.eventConversationUpdated, {
          'conversation': conv.toJson(),
        });
        return {'conversation': conv.toJson()};

      case HostMethods.conversationDelete:
        final deletedId = payload['id'] as String;
        // A turn left running would keep editing files and writing to a
        // conversation that no longer exists.
        await cancelTurn?.call(deletedId);
        final deleted = await db.deleteConversation(deletedId);
        turnFiles.remove(deletedId);
        await deleteAttachments?.call(deletedId);
        emitEvent(HostMethods.eventConversationDeleted, {'id': deletedId});
        return {'deleted': deleted};

      case HostMethods.conversationMessages:
        final convId = payload['conversationId'] as String;
        final msgs = await db.listMessages(convId);
        return {
          'messages': msgs.map((m) => m.toJson()).toList(),
          // The last turn's changed files; absent when not known.
          'turnChangedFiles': ?turnFiles.get(convId),
        };

      case HostMethods.conversationSwitchProvider:
        return _switchProvider(payload);

      default:
        throw UnsupportedError('Unknown method: $method');
    }
  }

  Future<Map<String, Object?>> _switchProvider(
    Map<String, Object?> payload,
  ) async {
    final conv = Conversation.fromJson(
      (payload['conversation'] as Map).cast<String, Object?>(),
    );
    final toProvider = ProviderKind.values.byName(
      payload['toProvider'] as String,
    );
    final handoff = ContextHandoffBuilder.buildHandoffPrompt(
      fromProvider: conv.provider,
      toProvider: toProvider,
      conversationTitle: conv.title,
      recentMessages: (payload['recentMessages'] as List? ?? const [])
          .cast<String>(),
      modifiedFiles: (payload['modifiedFiles'] as List? ?? const [])
          .cast<String>(),
      projectRules: payload['projectRules'] as String?,
    );
    final updated = conv.copyWith(
      provider: toProvider,
      nativeSessionId: null,
      model: payload['model'] as String?,
      updatedAt: DateTime.now().toUtc(),
    );
    await db.upsertConversation(updated);
    emitEvent(HostMethods.eventConversationUpdated, {
      'conversation': updated.toJson(),
    });
    return {'conversation': updated.toJson(), 'handoffPrompt': handoff};
  }
}
