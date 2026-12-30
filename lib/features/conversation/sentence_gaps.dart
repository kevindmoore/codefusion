/// Puts back the paragraph break missing between two parts of a reply.
///
/// The Host used to join what an agent wrote before and after a tool call
/// with nothing between, so saved replies read "I'll check the file.Found
/// it." New replies are saved with the break; this repairs older ones as
/// they are shown. Code is left alone, and so are names such as
/// `System.Text`: the word before the stop must be an ordinary lowercase
/// word, or end in code, a bracket, a quote or a number. After a name the
/// next word must be one that usually starts a sentence.
String restoreSentenceGaps(String text) {
  if (!_maybe.hasMatch(text)) return text;
  final out = StringBuffer();
  var start = 0;
  for (final code in _code.allMatches(text)) {
    // One placeholder per code span, so text on both sides is seen together.
    out
      ..write(text.substring(start, code.start))
      ..write(_mark);
    start = code.end;
  }
  out.write(text.substring(start));
  final codes = _code.allMatches(text).map((m) => m[0]!).iterator;
  final prose = out.toString();
  return prose
      .replaceAllMapped(_glued, (m) {
        final found = m[0]!;
        if (!found.endsWith('**')) return '$found\n\n';
        // Bold that starts here belongs to the next paragraph.
        final line = prose.substring(
          prose.lastIndexOf('\n', m.start) + 1,
          m.end,
        );
        return '**'.allMatches(line).length.isEven
            ? '$found\n\n'
            : '${found.substring(0, found.length - 2)}\n\n**';
      })
      .replaceAllMapped(_mark, (_) => (codes..moveNext()).current);
}

const _mark = '\u0000';

/// A quick check that most replies fail.
final _maybe = RegExp(r'[.!?:](?:\*\*)?[A-Z`]');
final _code = RegExp(r'```[\s\S]*?(?:```|$)|`[^`\n]+`');
final _glued = RegExp(
  '(?:(?:(?<![A-Za-z0-9_./@-])[a-z][a-z\'’-]*|[a-z]-[a-z]+|[)\\]"”*`$_mark]|(?<![\\w.])\\d+)'
  '[.!?:](?:\\*\\*)?'
  '(?=(?:\\*\\*)?(?:[A-Z][a-z]+(?:[ ,\'’]|-[a-z])|I(?:[ ]|[\'’][a-z])|A |$_mark ))'
  // After a name ("in Chrome.Both") only before a usual first word.
  '|(?<![A-Za-z0-9_./@-])[A-Z][A-Za-z0-9]*[.!?:](?:\\*\\*)?'
  '(?=(?:\\*\\*)?(?:The|This|That|These|Those|There|Now|Next|Both|All|It|'
  'Let|Here|And|But|So|Then|Two|One|My|Your|You|No|Yes|I)(?:[ ,]|[\'’][a-z])))',
);
