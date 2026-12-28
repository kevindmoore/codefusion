import 'dart:convert';

import 'package:core/core.dart';
import 'package:persistence/persistence.dart';

/// Keeps the files each turn changed as an entry of the transcript, so every
/// turn has its own list for as long as the chat exists.
class TurnFilesTranscript {
  TurnFilesTranscript(this.db);

  final CodeFusionDatabase db;

  /// Saves the files a turn changed in the transcript, after its reply, so
  /// every turn keeps its own list. Does nothing when there are none.
  Future<void> record(
    String convId,
    List<Map<String, Object?>>? files, {
    DateTime? at,
  }) async {
    if (files == null || files.isEmpty) return;
    if (await db.getConversation(convId) == null) return;
    final now = DateTime.now().toUtc();
    await db.appendMessage(
      ConversationMessage(
        id: 'files-$convId-${now.microsecondsSinceEpoch}',
        conversationId: convId,
        role: 'files',
        // What an app from before these lists shows in their place.
        text: files.length == 1
            ? 'Changed 1 file'
            : 'Changed ${files.length} files',
        toolDetails: jsonEncode(files),
        createdAt: at ?? now,
      ),
    );
  }

  /// Puts the lists in [kept] (each chat's last turn, saved before lists were
  /// part of the transcript) into their transcripts. Safe to run each start.
  Future<void> adopt(Map<String, List<Map<String, Object?>>> kept) async {
    for (final MapEntry(key: convId, value: files) in kept.entries) {
      final messages = await db.listMessages(convId);
      final turn = messages.lastIndexWhere((m) => m.role == 'user');
      if (turn < 0 || messages.skip(turn).any((m) => m.role == 'files')) {
        continue;
      }
      await record(convId, files, at: messages.last.createdAt);
    }
  }
}
