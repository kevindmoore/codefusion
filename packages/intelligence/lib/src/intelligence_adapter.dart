import 'dart:io';

import 'package:core/core.dart';

abstract interface class IntelligenceAdapter {
  String get id;
  Future<IntelligenceStatus> detectStatus({
    bool enabled = false,
    IntelligenceMode mode = IntelligenceMode.standard,
  });
  Future<String?> buildSystemPromptAppend({
    required ProviderKind provider,
    required String projectRoot,
  });
}

class StandardContextCompiler {
  static String compile({
    required List<MemoryEntry> relevantEntries,
    String? projectMarkdownRules,
  }) {
    final buf = StringBuffer();
    if (projectMarkdownRules != null &&
        projectMarkdownRules.trim().isNotEmpty) {
      buf
        ..writeln('# Project Guidelines')
        ..writeln(projectMarkdownRules.trim())
        ..writeln();
    }
    if (relevantEntries.isNotEmpty) {
      buf.writeln('# Relevant Persistent Context');
      for (final entry in relevantEntries) {
        buf.writeln('- [${entry.scope.name}] ${entry.title}: ${entry.content}');
      }
    }
    return buf.toString().trim();
  }
}

class LifeOsAdapter implements IntelligenceAdapter {
  LifeOsAdapter({String? lifeosRoot})
    : lifeosRoot =
          lifeosRoot ?? '${Platform.environment['HOME'] ?? ''}/.claude/LIFEOS';

  final String lifeosRoot;

  @override
  String get id => 'lifeos';

  @override
  Future<IntelligenceStatus> detectStatus({
    bool enabled = false,
    IntelligenceMode mode = IntelligenceMode.standard,
  }) async {
    final dir = Directory(lifeosRoot);
    final promptFile = File('$lifeosRoot/LIFEOS_SYSTEM_PROMPT.md');
    final versionFile = File('$lifeosRoot/VERSION');
    final installed = dir.existsSync() && promptFile.existsSync();

    if (!installed) {
      return const IntelligenceStatus(
        frameworkId: 'lifeos',
        isInstalled: false,
        isEnabled: false,
        mode: IntelligenceMode.standard,
      );
    }

    final version = versionFile.existsSync()
        ? versionFile.readAsStringSync().trim()
        : null;
    return IntelligenceStatus(
      frameworkId: 'lifeos',
      isInstalled: true,
      isEnabled: enabled,
      version: version,
      mode: enabled ? mode : IntelligenceMode.standard,
      capabilities: const [
        ProviderIntelligenceCapability(
          provider: ProviderKind.claudeCode,
          supportsFullIntegration: true,
          supportsWrappedContext: true,
          note: 'Full integration (system prompt, hooks, MCP profiles, Cortex memory)',
        ),
        ProviderIntelligenceCapability(
          provider: ProviderKind.codex,
          supportsFullIntegration: false,
          supportsWrappedContext: true,
          note: 'Wrapped via AGENTS.md + hook bridge + permission mirroring',
        ),
        ProviderIntelligenceCapability(
          provider: ProviderKind.antigravity,
          supportsFullIntegration: false,
          supportsWrappedContext: true,
          note:
              'Wrapped via ACP systemPrompt.append + Cortex context injection',
        ),
        ProviderIntelligenceCapability(
          provider: ProviderKind.openCode,
          supportsFullIntegration: false,
          supportsWrappedContext: true,
          note: 'Wrapped context & rules injection',
        ),
        ProviderIntelligenceCapability(
          provider: ProviderKind.lmStudio,
          supportsFullIntegration: false,
          supportsWrappedContext: true,
          note: 'System prompt context injection only',
        ),
      ],
    );
  }

  @override
  Future<String?> buildSystemPromptAppend({
    required ProviderKind provider,
    required String projectRoot,
  }) async {
    final promptFile = File('$lifeosRoot/LIFEOS_SYSTEM_PROMPT.md');
    if (!promptFile.existsSync()) return null;
    // Read-only bounded excerpt so we never mutate or bloat non-Claude prompts.
    final content = await promptFile.readAsString();
    const maxChars = 4000;
    return content.length > maxChars ? content.substring(0, maxChars) : content;
  }
}
