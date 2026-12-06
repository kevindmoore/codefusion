class ConversationError {
  const ConversationError({
    required this.id,
    required this.conversationId,
    required this.title,
    required this.message,
    this.toolName,
    this.toolInput,
    this.kind = ConversationErrorKind.turn,
    required this.createdAt,
  });

  final String id;
  final String conversationId;
  final String title;
  final String message;
  final String? toolName;
  final String? toolInput;
  final ConversationErrorKind kind;
  final DateTime createdAt;

  /// Claude can't resume a session it no longer has; a retry must start a
  /// new one.
  bool get isLostSession {
    final m = message.toLowerCase();
    return m.contains('no conversation found') ||
        (m.contains('session') && m.contains('not found'));
  }
}

enum ConversationErrorKind {
  /// A tool call failed inside a turn. The agent often works past it; when
  /// the turn then completes, the error is resolved.
  tool,

  /// The turn itself failed. The user can retry it.
  turn,
}
