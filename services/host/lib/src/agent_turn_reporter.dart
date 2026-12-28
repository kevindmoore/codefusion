import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/permission_broker.dart';
import 'package:codefusion_host/src/permissions/host_permission_handler.dart';
import 'package:codefusion_host/src/permissions/permission_suggester.dart';
import 'package:codefusion_host/src/turn_files_transcript.dart';
import 'package:core/core.dart';
import 'package:persistence/persistence.dart';

/// Records what happens to a turn in the conversation and tells the app:
/// notes, errors, the end of a stopped or failed turn, and permission
/// prompts.
class AgentTurnReporter {
  AgentTurnReporter({
    required this.db,
    required this.emitEvent,
    required this.log,
    required this.permissions,
  });

  final CodeFusionDatabase db;
  final void Function(String method, Map<String, Object?> payload) emitEvent;
  final HostLog log;
  final HostPermissionHandler permissions;
  late final files = TurnFilesTranscript(db);

  /// A short system note in the transcript (like the Auto routing line).
  Future<void> note(String convId, String text) async {
    final now = DateTime.now().toUtc();
    await db.appendMessage(
      ConversationMessage(
        id: 'note-${now.microsecondsSinceEpoch}',
        conversationId: convId,
        role: 'routing',
        text: text,
        createdAt: now,
      ),
    );
    emitEvent(HostMethods.eventAgentDelta, {
      'conversationId': convId,
      'role': 'routing',
      'text': text,
      'done': false,
    });
  }

  /// Sets the conversation's status and tells the app, mid-turn.
  Future<void> setStatus(String convId, ConversationStatus status) async {
    await db.updateConversationSession(convId, status: status);
    emitEvent(HostMethods.eventAgentDelta, {
      'conversationId': convId,
      'status': status.name,
      'done': false,
    });
  }

  /// Ends a turn the user stopped. Whatever the agent had written so far is
  /// kept; the conversation is idle again (or still working when another
  /// message is about to run). A stop is not a failure.
  Future<void> stopped(
    String convId, {
    String partialReply = '',
    bool moreWaiting = false,
    List<Map<String, Object?>>? turnChangedFiles,
  }) async {
    final exists = await db.getConversation(convId) != null;
    if (exists && partialReply.isNotEmpty) {
      await db.appendMessage(
        ConversationMessage(
          id: 'asst-${DateTime.now().microsecondsSinceEpoch}',
          conversationId: convId,
          role: 'assistant',
          text: partialReply,
          createdAt: DateTime.now().toUtc(),
        ),
      );
    }
    await files.record(convId, turnChangedFiles);
    final status = moreWaiting
        ? ConversationStatus.working
        : ConversationStatus.idle;
    if (exists) await db.updateConversationSession(convId, status: status);
    log.info('turn', 'stopped by the user [conversation $convId]');
    emitEvent(HostMethods.eventAgentDelta, {
      'conversationId': convId,
      'role': 'assistant',
      'status': status.name,
      'text': '',
      'done': true,
      'cancelled': true,
      'turnChangedFiles': ?turnChangedFiles,
    });
  }

  /// Records a turn that failed outside the provider stream.
  Future<void> failTurn(
    String convId,
    Object e,
    StackTrace st, {
    List<Map<String, Object?>>? turnChangedFiles,
  }) async {
    final errNow = DateTime.now().toUtc();
    // Keep the failure in the conversation, so it is still there after
    // the app or Host restarts.
    await db.appendMessage(
      ConversationMessage(
        id: 'err-${errNow.microsecondsSinceEpoch}',
        conversationId: convId,
        role: 'assistant',
        text: 'Error: $e',
        createdAt: errNow,
      ),
    );
    await files.record(convId, turnChangedFiles);
    await db.updateConversationSession(
      convId,
      status: ConversationStatus.failed,
    );
    reportError(
      convId,
      errNow,
      title: 'Agent error',
      message: e.toString(),
      kind: 'turn',
      stack: st,
    );
    emitEvent(HostMethods.eventAgentDelta, {
      'conversationId': convId,
      'role': 'assistant',
      'status': ConversationStatus.failed.name,
      'text': 'Error: $e',
      'done': true,
      'turnChangedFiles': ?turnChangedFiles,
    });
  }

  /// Logs an error and sends it to the app. [kind] is `tool` for a tool call
  /// that failed inside a turn (the agent often works past it) or `turn` for
  /// a turn that ended in failure (the user can retry it). A [denied] tool
  /// call was the user's choice, so it is logged as a warning, not an error.
  void reportError(
    String convId,
    DateTime at, {
    required String title,
    required String message,
    required String kind,
    String? toolName,
    String? toolInput,
    StackTrace? stack,
    bool denied = false,
  }) {
    final input = toolInput == null || toolInput.length <= 300
        ? toolInput
        : '${toolInput.substring(0, 300)}…';
    final line = input == null ? title : '$title ($input)';
    if (denied) {
      log.warn('denied', '$line [conversation $convId]');
    } else {
      log.error(
        kind,
        line,
        conversationId: convId,
        error: message,
        stack: stack,
      );
    }
    emitEvent(HostMethods.eventAgentError, {
      'id': 'err-${at.microsecondsSinceEpoch}',
      'conversationId': convId,
      'title': title,
      'message': message,
      'kind': kind,
      'toolName': ?toolName,
      'toolInput': ?toolInput,
      'createdAt': at.toIso8601String(),
    });
  }

  /// Marks the conversation as waiting, sends the prompt with both rules it
  /// can remember, and waits for the user's answer.
  Future<PermissionResponse> askUser(
    String convId,
    String reqId,
    String toolName,
    String desc,
    PermissionSuggestion suggestion,
  ) async {
    await setStatus(convId, ConversationStatus.waitingForPermission);
    final response = await _shown(reqId, {
      'requestId': reqId,
      'conversationId': convId,
      'toolName': toolName,
      'description': desc,
      'exactRule': suggestion.exact,
      'broadRule': suggestion.broad,
      'segmentRules': suggestion.segmentRules,
      'alreadyAllowed': suggestion.alreadyAllowed,
      'note': ?suggestion.note,
    }, () => permissions.broker.requestApproval(reqId));
    emitEvent(HostMethods.eventPermissionResolved, {
      'requestId': reqId,
      'conversationId': convId,
    });
    await setStatus(convId, ConversationStatus.working);
    return response;
  }

  /// Sends the agent's questions to the user and waits for the answers. No
  /// rule can answer for the user, so none is offered or saved.
  Future<Map<String, String>?> askQuestions(
    String convId,
    String reqId,
    String toolName,
    String desc,
  ) async {
    await setStatus(convId, ConversationStatus.waitingForPermission);
    final answers = await _shown(reqId, {
      'requestId': reqId,
      'conversationId': convId,
      'toolName': toolName,
      'description': desc,
    }, () => permissions.broker.requestAnswers(reqId));
    emitEvent(HostMethods.eventPermissionResolved, {
      'requestId': reqId,
      'conversationId': convId,
    });
    await setStatus(convId, ConversationStatus.working);
    return answers;
  }

  /// Sends the prompt and keeps it listed for `permission.pending` until
  /// [wait] ends, however it ends (answer, Stop, Host shutdown).
  Future<T> _shown<T>(
    String reqId,
    Map<String, Object?> payload,
    Future<T> Function() wait,
  ) async {
    permissions.broker.show(reqId, payload);
    try {
      emitEvent(HostMethods.eventPermissionRequested, payload);
      return await wait();
    } finally {
      permissions.broker.hide(reqId);
    }
  }
}
