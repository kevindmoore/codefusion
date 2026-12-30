import 'package:core/core.dart';

/// Builds a turn's reply from the pieces a provider sends.
///
/// An agent writes, runs a tool, then writes again. Those are separate
/// paragraphs, but no provider sends a line break between them, so joined as
/// they came they read "I'll check the file.Found it."
class TurnReplyText {
  TurnReplyText({required this.wholeMessages});

  /// Whether every piece is a finished message, rather than a few words of
  /// one still being written.
  final bool wholeMessages;

  static bool sendsWholeMessages(ProviderKind kind) =>
      kind == ProviderKind.claudeCode || kind == ProviderKind.codex;

  final _buffer = StringBuffer();
  bool _afterTool = false;
  bool _endsWithBreak = true;

  String get text => _buffer.toString();

  void toolCalled() => _afterTool = true;

  /// Adds [piece]. Returns the break an app following along must show before
  /// it: none after a tool call, where the app starts a new message anyway.
  String add(String piece) {
    if (piece.isEmpty) return '';
    final afterTool = _afterTool;
    // Some providers send a lone line break first; wait for the words.
    if (piece.trim().isNotEmpty) _afterTool = false;
    final needed =
        (afterTool || wholeMessages) &&
        !_endsWithBreak &&
        !piece.startsWith('\n');
    if (needed) _buffer.write('\n\n');
    _buffer.write(piece);
    _endsWithBreak = piece.endsWith('\n');
    return needed && !afterTool ? '\n\n' : '';
  }
}
