import 'package:codefusion_host/src/permissions/shell_simple_command.dart';

/// What the variables in one script can hold, judged from every place the
/// script sets them. Quoted text counts too, and anything unclear is "no", so
/// a doubt becomes a prompt.
class ShellVariables {
  ShellVariables(String script, this._commands) : _text = joinLines(script);

  final String _text;
  final List<ShellSimpleCommand> _commands;

  /// Builtins (bash and zsh) that can set a variable from text or run code
  /// in this shell.
  static const _setters = {
    ..._declarations,
    'read', 'mapfile', 'readarray', 'getopts', 'eval', 'source', '.', //
    'let', 'select', 'set', 'print', 'vared', 'sysread', 'zmodload', 'zstat',
    'zparseopts', 'zstyle', 'zformat', 'emulate', 'autoload', 'alias',
    'enable', 'bind', 'compgen', 'complete',
  };

  /// The setters that name their variable in plain sight: `export X=1`.
  static const _declarations = {
    'export', 'declare', 'typeset', 'local', 'readonly', 'integer', 'float', //
  };

  static const _end = r'(?=[\s;&|)]|$)';

  /// `$((...))` as a value; [ShellSimpleCommand]s inside it are not possible.
  static const _sum =
      r'\$\(\([^\[\]{}`"'
      "'"
      r']*?\)\)';
  static const _range = r'\{\d+\.\.\d+\}|\$\(seq(?:[ \t]+-?\d+)+\)';

  static final _number = RegExp('("?)(?:-?\\d+|$_sum)\\1$_end');
  static final _numberList = RegExp(
    '[ \\t]+in[ \\t]+(?:(?:\\d+[ \\t]*)+|(?:$_range)[ \\t]*)(?=[;\\n]|\$)',
  );

  /// Text with no `/`, and no `~` or `$` that could become one.
  static const _plain = r'[\w.+:@%,-]';
  static const _date =
      r'\$\(date(?:[ \t]+-u)?[ \t]+\+["'
      "'"
      r']?[\w%.:-]+["'
      "'"
      r']?\)';
  static final _name = RegExp(
    '(?:$_plain*|"$_plain*"|\'$_plain*\'|("?)(?:$_sum|$_date)\\1)$_end',
  );

  /// Loop words may hold `*`: file names it matches have no `/` either.
  static const _word = r'[\w.+:@%,*?-]';
  static final _nameList = RegExp(
    '[ \\t]+in(?:[ \\t]+(?:$_word+|"$_word*"|\'$_word*\'|$_range)'
    '(?=[\\s;]|\$))+[ \\t]*(?=[;\\n]|\$)',
  );

  /// [script] with its `\` line continuations joined, as the shell reads it.
  static String joinLines(String script) =>
      script.replaceAll(RegExp(r'\\\r?\n'), '');

  /// Whether [c] is a builtin that might set some variable.
  static bool mightSet(ShellSimpleCommand c) {
    if (c.name.isEmpty && c.unsafe) return true;
    if (_setters.contains(c.name)) return true;
    // `printf -v name` stores its output.
    return c.name == 'printf' &&
        !RegExp(r'''^printf\s+["']?[^\s"'\\$-]''').hasMatch(c.text) &&
        !RegExp(r'''^printf\s+(["'])\\''').hasMatch(c.text);
  }

  /// Whether [name] only ever holds numbers in [text] (see [joinLines]).
  static bool onlyNumbers(String name, String text) =>
      _everyValue(name, text, value: _number, list: _numberList);

  /// Whether [name] is set here, and never to anything with a `/` in it. As
  /// part of a file name it then cannot lead to another folder.
  bool holdsNoSlash(String name) =>
      !_setByBuiltin(name) &&
      _everyValue(name, _text, value: _name, list: _nameList);

  /// Whether one plain `name=value` is the only place that sets [name].
  bool setOnce(String name) =>
      !_setByBuiltin(name) &&
      !_setInside(name, _text) &&
      _loops(name, _text).isEmpty &&
      _assignments(name, _text).length == 1;

  /// Whether a builtin might set [name]. `export OTHER=1` and `read other`
  /// say what they set; `eval` or `export "$x"` could set anything.
  bool _setByBuiltin(String name) => _commands.where(mightSet).any((c) {
    if (_declarations.contains(c.name)) {
      return RegExp('\\s["\']?[\$`-]|(?<!\\w)$name(?!\\w)').hasMatch(c.text);
    }
    return c.name != 'read' ||
        RegExp('[\$`]|(?<!\\w)$name(?!\\w)').hasMatch(c.text);
  });

  /// Every place [text] sets [name] must give it a [value] (or, in a loop,
  /// a [list]), and there must be one.
  static bool _everyValue(
    String name,
    String text, {
    required RegExp value,
    required RegExp list,
  }) {
    if (_setInside(name, text)) return false;
    final assignments = _assignments(name, text);
    final loops = _loops(name, text);
    return (assignments.isNotEmpty || loops.isNotEmpty) &&
        assignments.every((m) => value.matchAsPrefix(text, m.end) != null) &&
        loops.every((m) => list.matchAsPrefix(text, m.end) != null);
  }

  /// `${name:=x}` and `name[0]=x` set it too.
  static bool _setInside(String name, String text) =>
      RegExp('\\\$\\{$name:?=|(?<![\\w\$])$name\\[').hasMatch(text);

  static Iterable<Match> _assignments(String name, String text) =>
      RegExp('(?<![\\w\$-])$name\\+?=(?!=)').allMatches(text);

  /// Loops over [name], also as a later one of zsh's `for a b in ...`.
  static Iterable<Match> _loops(String name, String text) => RegExp(
    '(?<!\\w)(?:for|select|foreach)\\s+(?:(?!in\\s)\\w+\\s+)*?$name(?!\\w)',
  ).allMatches(text);
}
