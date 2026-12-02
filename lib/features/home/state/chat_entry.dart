class ChatEntry {
  const ChatEntry({
    required this.id,
    required this.role, // user | assistant | tool
    required this.text,
    this.toolDetails,
    this.isStreaming = false,
  });

  final String id;
  final String role;
  final String text;
  final String? toolDetails;
  final bool isStreaming;
}
