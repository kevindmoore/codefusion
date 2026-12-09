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
    this.onQuestion,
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

  /// Asks the user the questions the agent put to them (Claude's
  /// `AskUserQuestion` tool). [input] is the tool's input, with a
  /// `questions` list. Returns each question's text mapped to the answer
  /// chosen, or `null` when the user declined to answer. Without it, such a
  /// request is handled like any other permission request.
  final Future<Map<String, String>?> Function(
    String requestId,
    Map<String, Object?> input,
  )?
  onQuestion;
}
