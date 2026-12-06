import 'package:codefusion_host/src/host_log.dart';
import 'package:core/core.dart';
import 'package:persistence/persistence.dart';

/// Runs when the Host starts. A turn that was running (or waiting for a
/// permission answer) when the Host stopped can't continue: its provider
/// process is gone. Each such conversation is marked failed, gets a message
/// saying what happened, and the event is logged, so the user sees why it
/// stopped instead of a conversation stuck on "working".
class StaleTurnRecovery {
  StaleTurnRecovery(this.db, this.log);

  final CodeFusionDatabase db;
  final HostLog log;

  static const message =
      'Error: the Host restarted while this turn was running, so it stopped '
      'part-way. Send your message again to continue.';

  /// Returns the ids of the conversations it recovered.
  Future<List<String>> run() async {
    final ids = await db.staleWorkingConversationIds();
    for (final id in ids) {
      final now = DateTime.now().toUtc();
      await db.appendMessage(
        ConversationMessage(
          id: 'err-${now.microsecondsSinceEpoch}',
          conversationId: id,
          role: 'assistant',
          text: message,
          createdAt: now,
        ),
      );
      await db.updateConversationSession(id, status: ConversationStatus.failed);
      log.warn(
        'recovery',
        'turn interrupted by Host restart [conversation $id]',
      );
    }
    return ids;
  }
}
