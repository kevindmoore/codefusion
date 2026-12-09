import 'package:codefusion_host/src/permissions/shell_command_normalizer.dart';
import 'package:codefusion_host/src/permissions/shell_parse_result.dart';
import 'package:codefusion_host/src/permissions/shell_simple_command.dart';

export 'package:codefusion_host/src/permissions/shell_parse_result.dart';
export 'package:codefusion_host/src/permissions/shell_simple_command.dart';

/// A small shell parser for permission checks. It follows quotes, escapes,
/// heredocs, subshells and command substitutions so that each command is
/// judged on its own and quoted text is never mistaken for a command.
///
/// It fails closed: syntax it does not fully model (`$'...'`, `$[...]`,
/// arithmetic on names, `[[ ]]`, `let`, function definitions, arrays,
/// subscripted or indirect `${...}`) marks the result [ShellParseResult.opaque],
/// so the command needs an exact rule or a prompt.
class ShellCommandParser {
  const ShellCommandParser._();

  static ShellParseResult parse(String script) {
    final p = _Parser(script)..parseList(inSubstitution: false);
    final resolved = <String, String>{
      for (final e in p.assignments.entries)
        if (e.value != null) e.key: e.value!,
    };
    return ShellParseResult(
      List.unmodifiable(p.commands),
      opaque: p.opaque,
      assignments: Map.unmodifiable(resolved),
    );
  }
}

typedef _Heredoc = ({String delimiter, bool stripTabs, bool quoted});

class _Parser {
  _Parser(this.src);

  final String src;
  int i = 0;
  bool opaque = false;
  final commands = <ShellSimpleCommand>[];
  final assignments = <String, String?>{};

  static final _simpleAssignment = RegExp(r'^([A-Za-z_][A-Za-z0-9_]*)=(.*)$');

  static const _separators = ';&|<>()\n';

  /// Arithmetic made only of numbers and operators. Anything else (a name,
  /// `$x`, `a[...]`) is evaluated recursively by bash and can run `$(...)`.
  static final _plainArithmetic = RegExp(r'^[0-9\s+\-*/%()<>=!&|^~?:,]*$');

  String _at(int index) => index < src.length ? src[index] : '';

  /// Parses commands until the end, or past the `)` that closes a `$(`.
  void parseList({required bool inSubstitution}) {
    final buf = StringBuffer();
    final redirects = <String>[];
    var parenDepth = 0;
    final heredocs = <_Heredoc>[];

    void flush() {
      _addCommand(buf.toString(), List.of(redirects));
      buf.clear();
      redirects.clear();
    }

    void redirect({String prefix = ''}) {
      final target = _readRedirect(buf, prefix: prefix);
      if (target != null) redirects.add(target);
    }

    while (i < src.length) {
      final ch = src[i];
      final next = _at(i + 1);

      if (ch == r'\') {
        if (next != '\n') buf.write('$ch$next');
        i += 2;
      } else if (ch == "'") {
        final end = src.indexOf("'", i + 1);
        if (end < 0) {
          opaque = true;
          buf.write(src.substring(i));
          i = src.length;
        } else {
          buf.write(src.substring(i, end + 1));
          i = end + 1;
        }
      } else if (ch == r'$' && next == "'") {
        _readAnsiC(buf);
      } else if (ch == r'$' && next == '[') {
        _readOldArithmetic(buf);
      } else if (ch == r'$' && next == '{') {
        _readBrace(buf);
      } else if (ch == '"') {
        _readDoubleQuoted(buf);
      } else if (ch == '`') {
        _readBacktick(buf);
      } else if (ch == r'$' && next == '(') {
        _readDollarParen(buf);
      } else if ((ch == '<' || ch == '>') && next == '(') {
        final start = i;
        i += 2;
        parseList(inSubstitution: true);
        buf.write(src.substring(start, i));
      } else if (ch == '#' && _atWordStart(buf)) {
        while (i < src.length && src[i] != '\n') {
          i++;
        }
      } else if (ch == '(' && next == '(' && _atWordStart(buf)) {
        // `(( expr ))`: arithmetic that may evaluate names.
        opaque = true;
        final start = i;
        if (_skipArithmetic(i + 2, depth: 2)) {
          buf.write(src.substring(start, i));
        } else {
          // `((cmd); x)` is two subshells: read the outer one normally.
          i = start + 1;
          parenDepth++;
          buf.write(' ');
        }
      } else if (ch == '(') {
        // `name()` / `name ()` define a function; `x=(...)` and `@(...)`
        // are arrays and patterns. None of them is modelled.
        if (!_atWordStart(buf) || _emptyParens(i)) opaque = true;
        parenDepth++;
        buf.write(' ');
        i++;
      } else if (ch == ')') {
        i++;
        if (parenDepth > 0) {
          parenDepth--;
          flush();
        } else if (inSubstitution) {
          flush();
          return;
        } else {
          // A stray `)` means `case` arms or syntax we do not model.
          opaque = true;
          flush();
        }
      } else if ((ch == '&' && next == '&') || (ch == '|' && next == '|')) {
        flush();
        i += 2;
      } else if (ch == '|') {
        flush();
        i += next == '&' ? 2 : 1;
      } else if (ch == '&' && next == '>') {
        i++;
        redirect(prefix: '&');
      } else if (ch == '&' || ch == ';') {
        flush();
        i++;
      } else if (ch == '\n') {
        flush();
        i++;
        for (final doc in heredocs) {
          _skipHeredocBody(doc);
        }
        heredocs.clear();
      } else if (ch == '<' && src.startsWith('<<<', i)) {
        buf.write('<<<');
        i += 3;
      } else if (ch == '<' && next == '<') {
        final doc = _readHeredocStart(buf);
        if (doc != null) heredocs.add(doc);
      } else if (ch == '<' || ch == '>') {
        redirect();
      } else {
        buf.write(ch);
        i++;
      }
    }
    flush();
    if (inSubstitution) opaque = true;
  }

  bool _atWordStart(StringBuffer buf) {
    if (buf.isEmpty) return true;
    final s = buf.toString();
    return s[s.length - 1].trim().isEmpty;
  }

  /// Whether the `(` at [at] is followed only by blanks and `)`.
  bool _emptyParens(int at) {
    var j = at + 1;
    while (j < src.length && (src[j] == ' ' || src[j] == '\t')) {
      j++;
    }
    return _at(j) == ')';
  }

  /// `$'...'`: ANSI-C quoting, where `\'` does not end the string. Read with
  /// its escapes so the rest of the line is not misread, and never trusted.
  void _readAnsiC(StringBuffer buf) {
    opaque = true;
    final start = i;
    var j = i + 2;
    while (j < src.length && src[j] != "'") {
      j += src[j] == r'\' ? 2 : 1;
    }
    i = j < src.length ? j + 1 : src.length;
    buf.write(src.substring(start, i));
  }

  /// `$[...]`: old-style arithmetic. Skipped to its `]` so a `<<` inside is
  /// never read as a heredoc, and never trusted.
  void _readOldArithmetic(StringBuffer buf) {
    opaque = true;
    final start = i;
    var depth = 0;
    while (i < src.length) {
      final c = src[i++];
      if (c == '[') depth++;
      if (c == ']' && --depth == 0) break;
    }
    buf.write(src.substring(start, i));
  }

  /// Moves [i] past the `))` that closes arithmetic whose body starts at
  /// [from] with [depth] parens open. Returns whether it closed with two
  /// adjacent `)`, which is what makes it arithmetic and not `$( (...) )`.
  bool _skipArithmetic(int from, {required int depth}) {
    i = from;
    while (i < src.length) {
      final c = src[i];
      if (c == '(') depth++;
      if (c == ')') {
        depth--;
        if (depth == 1) {
          if (_at(i + 1) != ')') return false;
          i += 2;
          return true;
        }
      }
      i++;
    }
    return false;
  }

  /// Marks the result opaque when the `${` at [at] does more than read a
  /// plain variable: a subscript, indirection (`${!x}`) or substring offset
  /// (`${x:1}`) is arithmetic that can run `$(...)`.
  void _checkBraceExpansion(int at) {
    if (!_simpleBrace(src, at)) opaque = true;
  }

  /// `${...}`: read to its closing `}` as one unit, so text inside it (a
  /// ` #`, a `<<`, a `;`) is never read as a comment, heredoc or separator
  /// of the outer line. A body that could run something (`$`, a backtick),
  /// holds quotes or nested braces, or never closes is not trusted.
  void _readBrace(StringBuffer buf) {
    _checkBraceExpansion(i);
    final start = i;
    var j = i + 2;
    while (j < src.length && src[j] != '}') {
      final c = src[j];
      if (r'${`'
              "'\"\n\\"
          .contains(c)) {
        opaque = true;
      }
      j++;
    }
    if (j >= src.length) {
      opaque = true;
      i = src.length;
    } else {
      i = j + 1;
    }
    buf.write(src.substring(start, i));
  }

  static bool _simpleBrace(String s, int at) {
    var j = at + 2;
    if (j < s.length && s[j] == '#') j++;
    final nameStart = j;
    if (j < s.length && RegExp(r'[0-9@*#?$!-]').hasMatch(s[j]) && j == at + 2) {
      // Special and positional parameters such as `${1}` or `${@}`.
      j++;
    } else {
      while (j < s.length && RegExp(r'[A-Za-z0-9_]').hasMatch(s[j])) {
        j++;
      }
    }
    if (j == nameStart) return false;
    final rest = j < s.length ? s[j] : '';
    if (rest == '}') return true;
    if (rest == ':') {
      final op = j + 1 < s.length ? s[j + 1] : '';
      return '-=+?'.contains(op) && op.isNotEmpty;
    }
    return '-=+?%#/^,'.contains(rest) && rest.isNotEmpty;
  }

  /// Expansions in [text] (an unquoted heredoc body or similar) that could
  /// run a command.
  static bool _expandsCommands(String text) {
    if (text.contains(r'$(') || text.contains('`') || text.contains(r'$[')) {
      return true;
    }
    for (var j = text.indexOf(r'${'); j >= 0; j = text.indexOf(r'${', j + 1)) {
      if (!_simpleBrace(text, j)) return true;
    }
    return false;
  }

  void _readDoubleQuoted(StringBuffer buf) {
    buf.write('"');
    i++;
    while (i < src.length) {
      final c = src[i];
      if (c == r'\') {
        buf.write(src.substring(i, i + 2 > src.length ? src.length : i + 2));
        i += 2;
      } else if (c == '"') {
        buf.write('"');
        i++;
        return;
      } else if (c == '`') {
        _readBacktick(buf);
      } else if (c == r'$' && _at(i + 1) == '(') {
        _readDollarParen(buf);
      } else if (c == r'$' && _at(i + 1) == '[') {
        _readOldArithmetic(buf);
      } else {
        if (c == r'$' && _at(i + 1) == '{') _checkBraceExpansion(i);
        buf.write(c);
        i++;
      }
    }
    opaque = true;
  }

  void _readBacktick(StringBuffer buf) {
    final start = i;
    var end = i + 1;
    while (end < src.length && src[end] != '`') {
      end += src[end] == r'\' ? 2 : 1;
    }
    if (end >= src.length) {
      opaque = true;
      buf.write(src.substring(start));
      i = src.length;
      return;
    }
    final inner = src.substring(start + 1, end).replaceAll(r'\`', '`');
    final sub = _Parser(inner)..parseList(inSubstitution: false);
    commands.addAll(sub.commands);
    opaque = opaque || sub.opaque;
    buf.write(src.substring(start, end + 1));
    i = end + 1;
  }

  void _readDollarParen(StringBuffer buf) {
    final start = i;
    if (src.startsWith(r'$((', i)) {
      if (_skipArithmetic(start + 3, depth: 2)) {
        final body = src.substring(start + 3, i - 2);
        if (!_plainArithmetic.hasMatch(body)) opaque = true;
        buf.write(src.substring(start, i));
        return;
      }
      // `$((cmd) )` does not close with `))`: bash runs it as `$( (cmd) )`.
      opaque = true;
      i = start;
    }
    i += 2;
    parseList(inSubstitution: true);
    buf.write(src.substring(start, i));
  }

  /// Reads `>`, `>>`, `>|`, `<`, `<>`, `&>` or `>&` and its target. Returns
  /// the file it touches, or `null` for `/dev/null` and descriptors.
  String? _readRedirect(StringBuffer buf, {String prefix = ''}) {
    final start = i;
    i++;
    if (_at(i) == '>' || _at(i) == '|') i++;
    final dup = _at(i) == '&';
    if (dup) i++;
    while (i < src.length && (src[i] == ' ' || src[i] == '\t')) {
      i++;
    }
    final target = _readWord();
    buf.write('$prefix${src.substring(start, i)}');
    // `>&2`, `2>&1-`, `>&-` copy or close a descriptor; `>&file` is a file.
    if (dup && RegExp(r'^(\d+-?|-)$').hasMatch(target)) return null;
    const harmless = {'/dev/null', '/dev/stdout', '/dev/stderr'};
    return harmless.contains(target) ? null : target;
  }

  /// Reads one word with its quotes removed.
  String _readWord() {
    final word = StringBuffer();
    while (i < src.length) {
      final c = src[i];
      if (c == ' ' || c == '\t' || c == '\r' || _separators.contains(c)) break;
      if (c == "'" || c == '"') {
        final end = src.indexOf(c, i + 1);
        if (end < 0) {
          opaque = true;
          word.write(src.substring(i + 1));
          i = src.length;
          break;
        }
        final quoted = src.substring(i + 1, end);
        if (c == '"' && _expandsCommands(quoted)) opaque = true;
        word.write(quoted);
        i = end + 1;
      } else if (c == r'\') {
        word.write(_at(i + 1));
        i += 2;
      } else {
        if (c == '`') opaque = true;
        if (c == r'$' && "'[(".contains(_at(i + 1)) && _at(i + 1) != '') {
          opaque = true;
        }
        if (c == r'$' && _at(i + 1) == '{') _checkBraceExpansion(i);
        word.write(c);
        i++;
      }
    }
    return word.toString();
  }

  _Heredoc? _readHeredocStart(StringBuffer buf) {
    final start = i;
    i += 2;
    final stripTabs = _at(i) == '-';
    if (stripTabs) i++;
    while (i < src.length && (src[i] == ' ' || src[i] == '\t')) {
      i++;
    }
    final wordStart = i;
    final delimiter = _readWord();
    final quoted = src.substring(wordStart, i).contains(RegExp(r'''['"\\]'''));
    buf.write(src.substring(start, i));
    if (delimiter.isEmpty) {
      opaque = true;
      return null;
    }
    return (delimiter: delimiter, stripTabs: stripTabs, quoted: quoted);
  }

  void _skipHeredocBody(_Heredoc doc) {
    final body = StringBuffer();
    while (i < src.length) {
      var end = src.indexOf('\n', i);
      if (end < 0) end = src.length;
      var line = src.substring(i, end);
      i = end < src.length ? end + 1 : end;
      if (line.endsWith('\r')) line = line.substring(0, line.length - 1);
      if (doc.stripTabs) line = line.replaceFirst(RegExp(r'^\t+'), '');
      if (line == doc.delimiter) break;
      body.writeln(line);
    }
    // An unquoted heredoc body expands `$(...)`, `$[...]` and `${a[...]}`,
    // which can run a command.
    if (!doc.quoted && _expandsCommands(body.toString())) opaque = true;
  }

  void _addCommand(String raw, List<String> redirects) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    _recordBareAssignment(trimmed);
    final normalized = ShellCommandNormalizer.normalize(trimmed);
    if (normalized == null) {
      // A bare `> file` (or `} > file`) still writes a file.
      if (redirects.isNotEmpty) {
        commands.add(
          ShellSimpleCommand(
            raw: trimmed,
            text: '',
            name: '',
            unsafe: true,
            redirects: redirects,
          ),
        );
      }
      return;
    }
    if (normalized.opaque) opaque = true;
    commands.add(
      ShellSimpleCommand(
        raw: trimmed,
        text: normalized.text,
        name: normalized.name,
        unsafe: normalized.unsafe,
        redirects: redirects,
      ),
    );
  }

  /// Records a plain bare `NAME=VALUE` assignment (no spaces, globs, or
  /// command substitutions). Any variable assigned more than once is marked
  /// `null` so `RedirectPolicy` never guesses which value is active.
  void _recordBareAssignment(String trimmed) {
    final match = _simpleAssignment.firstMatch(trimmed);
    if (match == null) return;
    final name = match.group(1)!;
    var value = match.group(2)!;
    if (value.length >= 2 &&
        ((value.startsWith('"') && value.endsWith('"')) ||
            (value.startsWith("'") && value.endsWith("'")))) {
      value = value.substring(1, value.length - 1);
    }
    final dynamicOrUnsafe =
        value.contains(' ') ||
        value.contains('\t') ||
        value.contains('\n') ||
        value.contains('`') ||
        value.contains(r'$(') ||
        value.contains(r'$[') ||
        RegExp(r'[*?\[\]]').hasMatch(value);
    if (assignments.containsKey(name) || dynamicOrUnsafe) {
      assignments[name] = null;
    } else {
      assignments[name] = value;
    }
  }
}
