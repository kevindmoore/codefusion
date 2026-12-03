class ConversationError {
  const ConversationError({
    required this.id,
    required this.conversationId,
    required this.title,
    required this.message,
    this.toolName,
    this.toolInput,
    required this.createdAt,
  });

  final String id;
  final String conversationId;
  final String title;
  final String message;
  final String? toolName;
  final String? toolInput;
  final DateTime createdAt;
}
