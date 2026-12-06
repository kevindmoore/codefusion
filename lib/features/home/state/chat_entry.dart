class ChatEntry {
  const ChatEntry({
    required this.id,
    required this.role, // user | assistant | tool | routing
    required this.text,
    this.toolDetails,
    this.isStreaming = false,
  });

  final String id;
  final String role;
  final String text;
  final String? toolDetails;
  final bool isStreaming;

  /// `role: text` lines for a provider handoff. Auto routing lines are UI
  /// notes, not conversation content, so they are left out.
  static List<String> handoffLines(List<ChatEntry> entries) => [
    for (final e in entries)
      if (e.role != 'routing') '${e.role}: ${e.text}',
  ];
}
