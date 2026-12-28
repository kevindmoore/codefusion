import 'dart:io';

import 'package:core/core.dart';
import 'package:intelligence/intelligence.dart';
import 'package:persistence/persistence.dart';

/// Owns persistent memory requests, the LifeOS on/off state, and the context
/// that is attached to each agent turn.
class HostIntelligenceHandler {
  static const methods = {
    HostMethods.memoryList,
    HostMethods.memorySave,
    HostMethods.memoryDelete,
    HostMethods.memoryRetrieve,
    HostMethods.intelligenceStatus,
    HostMethods.intelligenceConfigure,
  };

  HostIntelligenceHandler({required this.db, required this.lifeOsAdapter});

  final CodeFusionDatabase db;
  final IntelligenceAdapter lifeOsAdapter;
  bool _lifeosEnabled = false;
  IntelligenceMode _mode = IntelligenceMode.standard;

  Future<Map<String, Object?>> handle(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.memoryList:
        final entries = await db.listMemory(
          projectId: payload['projectId'] as String?,
        );
        return {'entries': entries.map((e) => e.toJson()).toList()};
      case HostMethods.memorySave:
        final entry = MemoryEntry.fromJson(
          (payload['entry'] as Map).cast<String, Object?>(),
        );
        await db.upsertMemory(entry);
        return {'entry': entry.toJson()};
      case HostMethods.memoryDelete:
        return {'deleted': await db.deleteMemory(payload['id'] as String)};
      case HostMethods.memoryRetrieve:
        final entries = await db.retrieveRelevantMemory(
          query: payload['query'] as String? ?? '',
          projectId: payload['projectId'] as String?,
        );
        return {'entries': entries.map((e) => e.toJson()).toList()};
      case HostMethods.intelligenceConfigure:
        _lifeosEnabled = payload['enabled'] == true;
        final modeName = payload['mode'] as String?;
        if (modeName != null) _mode = IntelligenceMode.values.byName(modeName);
        return _status();
      case HostMethods.intelligenceStatus:
        return _status();
      default:
        throw UnsupportedError('Unknown intelligence method: $method');
    }
  }

  Future<Map<String, Object?>> _status() async {
    final status = await lifeOsAdapter.detectStatus(
      enabled: _lifeosEnabled,
      mode: _mode,
    );
    return {'status': status.toJson()};
  }

  /// Builds the system-prompt context for one agent turn: the LifeOS prompt
  /// when LifeOS is enabled, plus saved memory relevant to [prompt] for the
  /// conversation's project. Returns `null` when there is nothing to attach.
  ///
  /// Project rule files (CLAUDE.md, AGENTS.md) are not included because each
  /// provider CLI already loads its own from the working directory.
  ///
  /// A failure here never blocks the turn; it is reported on stderr and the
  /// turn runs without extra context.
  Future<String?> buildTurnContext({
    required String conversationId,
    required ProviderKind provider,
    required String workingDirectory,
    required String prompt,
  }) async {
    try {
      final parts = <String>[];
      if (_lifeosEnabled) {
        final lifeos = await lifeOsAdapter.buildSystemPromptAppend(
          provider: provider,
          projectRoot: workingDirectory,
        );
        if (lifeos != null && lifeos.trim().isNotEmpty) {
          parts.add(lifeos.trim());
        }
      }
      final conversation = await db.getConversation(conversationId);
      final memory = await db.retrieveRelevantMemory(
        query: prompt,
        projectId: conversation?.projectId,
      );
      final compiled = StandardContextCompiler.compile(relevantEntries: memory);
      if (compiled.isNotEmpty) parts.add(compiled);
      return parts.isEmpty ? null : parts.join('\n\n');
    } catch (e) {
      stderr.writeln(
        'CodeFusion: turn context skipped for $conversationId: $e',
      );
      return null;
    }
  }
}
