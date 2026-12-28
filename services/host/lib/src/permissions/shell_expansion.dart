/// Checks on `$` expansions for the shell parser.
class ShellExpansion {
  const ShellExpansion._();

  /// `${PIPESTATUS[0]}` or `${files[@]}`: an index that is only digits, `@`
  /// or `*` cannot run anything.
  static final _literalIndex = RegExp(
    r'\$\{#?[A-Za-z_][A-Za-z0-9_]*\[(\d+|@|\*)\]\}',
  );

  /// Whether the `${` at [at] in [s] only reads a plain variable, with at
  /// most a default or a pattern: no subscript, indirection or offset.
  static bool simpleBrace(String s, int at) {
    if (_literalIndex.matchAsPrefix(s, at) != null) return true;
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
  static bool runsCommands(String text) {
    if (text.contains(r'$(') || text.contains('`') || text.contains(r'$[')) {
      return true;
    }
    for (var j = text.indexOf(r'${'); j >= 0; j = text.indexOf(r'${', j + 1)) {
      if (!simpleBrace(text, j)) return true;
    }
    return false;
  }
}
