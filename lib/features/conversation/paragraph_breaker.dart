/// Breaks a long run of sentences into shorter paragraphs.
///
/// Models often answer in one wall of text. Rather than rely on a prompt
/// rule (which only helps one provider or one user), the chat view splits
/// long paragraphs at sentence ends so every reply reads the same way.
///
/// Text that is already short, or has no safe sentence break, is returned
/// unchanged. A break is never placed inside `inline code`, **bold** or a
/// path such as `lib/main.dart`, and only before a capital letter or a
/// backtick so abbreviations like "e.g. foo" stay intact.
const int _minLineLength = 220;
const int _targetChunkLength = 170;

final _sentenceEnd = RegExp(r'(?<=[.!?])\s+(?=[A-Z`*])');

/// Splits [line] into paragraphs separated by a blank line.
String breakLongParagraph(String line) {
  if (line.length < _minLineLength) return line;

  final sentences = _sentences(line);
  if (sentences.length < 3) return line;

  final chunks = <String>[];
  var current = '';
  for (final s in sentences) {
    current = current.isEmpty ? s : '$current $s';
    if (current.length >= _targetChunkLength) {
      chunks.add(current);
      current = '';
    }
  }
  if (current.isNotEmpty) {
    // Don't leave a lone short sentence dangling at the end.
    if (chunks.isNotEmpty && current.length < _targetChunkLength ~/ 3) {
      chunks[chunks.length - 1] = '${chunks.last} $current';
    } else {
      chunks.add(current);
    }
  }
  return chunks.join('\n\n');
}

/// Sentences of [text], never cutting inside backticks or bold markers.
List<String> _sentences(String text) {
  final out = <String>[];
  var start = 0;
  for (final m in _sentenceEnd.allMatches(text)) {
    final before = text.substring(start, m.start);
    if (_balanced(before)) {
      out.add(before);
      start = m.end;
    }
  }
  out.add(text.substring(start));
  return out;
}

bool _balanced(String s) {
  var ticks = 0;
  var bold = 0;
  for (var i = 0; i < s.length; i++) {
    if (s[i] == '`') ticks++;
    if (s.startsWith('**', i)) {
      bold++;
      i++;
    }
  }
  return ticks.isEven && bold.isEven;
}
