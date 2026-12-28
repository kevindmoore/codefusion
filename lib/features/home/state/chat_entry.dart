import 'dart:convert';

import 'package:core/core.dart';

class ChatEntry {
  const ChatEntry({
    required this.id,
    required this.role, // user | assistant | tool | routing | files
    required this.text,
    this.toolDetails,
    this.isStreaming = false,
  });

  final String id;
  final String role;
  final String text;
  final String? toolDetails;
  final bool isStreaming;

  /// The files a turn changed, for a `files` entry; empty for any other.
  List<GitChangedFile> get changedFiles {
    final raw = toolDetails;
    if (role != 'files' || raw == null) return const [];
    try {
      return [
        for (final f in jsonDecode(raw) as List)
          GitChangedFile.fromJson((f as Map).cast<String, Object?>()),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// `role: text` lines for a provider handoff. Auto routing lines and lists
  /// of changed files are UI notes, not conversation content, so they are
  /// left out.
  static List<String> handoffLines(List<ChatEntry> entries) => [
    for (final e in entries)
      if (e.role != 'routing' && e.role != 'files') '${e.role}: ${e.text}',
  ];
}
