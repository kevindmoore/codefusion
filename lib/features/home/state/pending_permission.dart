class PendingPermission {
  const PendingPermission({
    required this.requestId,
    required this.conversationId,
    required this.toolName,
    required this.description,
  });

  final String requestId;
  final String conversationId;
  final String toolName;
  final String description;
}
