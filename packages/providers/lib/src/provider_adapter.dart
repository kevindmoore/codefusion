import 'dart:async';

import 'package:core/core.dart';

class ProviderTurnRequest {
  const ProviderTurnRequest({
    required this.conversationId,
    required this.workingDirectory,
    required this.prompt,
    this.nativeSessionId,
    this.model,
    this.effort,
    this.systemPromptAppend,
    this.onPermissionRequest,
    this.protectedRules,
  });

  final String conversationId;
  final String workingDirectory;
  final String prompt;
  final String? nativeSessionId;
  final String? model;
  final String? effort;
  final String? systemPromptAppend;

  /// Tool rules that must stay refused without a prompt (Claude permission
  /// syntax). When set, adapters that load the provider's own settings turn
  /// the other deny rules there into prompts the user can answer in
  /// CodeFusion. `null` leaves the provider's settings as they are.
  final List<String>? protectedRules;

  /// The prompt with [systemPromptAppend] prepended as a fenced context
  /// block, for providers that have no system-prompt channel.
  String get promptWithContext {
    final context = systemPromptAppend?.trim();
    if (context == null || context.isEmpty) return prompt;
    return '<codefusion-context>\n$context\n</codefusion-context>\n\n$prompt';
  }

  /// Reasoning-effort levels the provider CLIs accept.
  static const allowedEfforts = {
    'none',
    'minimal',
    'low',
    'medium',
    'high',
    'xhigh',
    'max',
  };

  /// [effort] checked against [allowedEfforts]. It is interpolated into CLI
  /// arguments (`-c model_reasoning_effort=…` for Codex), so anything else
  /// is rejected rather than passed through.
  String? get validatedEffort {
    final value = effort?.trim();
    if (value == null || value.isEmpty) return null;
    if (!allowedEfforts.contains(value)) {
      throw ArgumentError.value(effort, 'effort', 'Unsupported effort level');
    }
    return value;
  }

  final Future<bool> Function(
    String requestId,
    String toolName,
    String description,
  )?
  onPermissionRequest;
}

abstract interface class AiProviderAdapter {
  ProviderCapabilities get capabilities;

  Future<bool> isAvailable();

  Stream<AgentEvent> runTurn(ProviderTurnRequest request);

  Future<void> cancel(String conversationId);
}

class ProviderRegistry {
  final Map<ProviderKind, AiProviderAdapter> _adapters = {};

  void register(AiProviderAdapter adapter) {
    _adapters[adapter.capabilities.kind] = adapter;
  }

  AiProviderAdapter? get(ProviderKind kind) => _adapters[kind];

  List<ProviderCapabilities> listCapabilities() =>
      _adapters.values.map((a) => a.capabilities).toList();
}

class ContextHandoffBuilder {
  static String buildHandoffPrompt({
    required ProviderKind fromProvider,
    required ProviderKind toProvider,
    required String conversationTitle,
    required List<String> recentMessages,
    List<String> modifiedFiles = const [],
    String? projectRules,
  }) {
    final buffer = StringBuffer()
      ..writeln('# CodeFusion Provider Handoff')
      ..writeln(
        'Continuing conversation "$conversationTitle" (switched from ${fromProvider.name} to ${toProvider.name}).',
      )
      ..writeln();

    if (projectRules != null && projectRules.trim().isNotEmpty) {
      buffer
        ..writeln('## Project Rules')
        ..writeln(projectRules.trim())
        ..writeln();
    }

    if (modifiedFiles.isNotEmpty) {
      buffer
        ..writeln('## Modified Files')
        ..writeln(modifiedFiles.map((f) => '- $f').join('\n'))
        ..writeln();
    }

    if (recentMessages.isNotEmpty) {
      buffer
        ..writeln('## Recent Context')
        ..writeln(recentMessages.take(8).join('\n---\n'))
        ..writeln();
    }

    buffer.writeln('Continue assisting with the active assignment.');
    return buffer.toString();
  }
}
