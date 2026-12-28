/// What [ShellCommandNormalizer.normalize] found in one segment.
typedef NormalizedShellCommand = ({
  String text,
  String name,
  bool unsafe,
  bool opaque,
  Set<String> variables,
});

/// Finds where the executable starts in one simple command, and flags
/// variable assignments and syntax the permission checks must not trust.
class ShellCommandNormalizer {
  const ShellCommandNormalizer._();

  static const _syntaxOnly = {
    'fi', 'done', 'esac', '}', 'then', 'else', 'do', //
  };
  static const _headers = {'for', 'select', 'case', 'in'};
  static const _prefixes = {
    'if', 'elif', 'then', 'else', 'do', 'while', 'until', 'time', //
    'nohup', 'exec', 'command', 'builtin', 'env', '!', '{',
  };

  /// Words that start syntax this parser does not model: function
  /// definitions, and arithmetic evaluation (`let`, `[[ ]]`), which runs
  /// `$(...)` hidden in array subscripts.
  static const _opaqueWords = {'function', 'let', '[[', '((', 'coproc'};

  /// Builtins that set variables from their arguments.
  static const _declarations = {
    'export', 'declare', 'typeset', 'local', 'readonly', //
  };

  /// Variables known not to change which program runs or what it loads.
  /// Assigning any other variable (`PATH`, `GIT_EXTERNAL_DIFF`, `EDITOR`,
  /// `HOME`, `npm_config_*`...) makes the command need an exact rule.
  static final _harmlessVar = RegExp(
    r'^(CI|TERM|COLORTERM|NO_COLOR|FORCE_COLOR|CLICOLOR|CLICOLOR_FORCE|'
    r'COLUMNS|LINES|LANG|LANGUAGE|LC_[A-Z]+|TZ|DEBUG|VERBOSE|'
    r'RUST_BACKTRACE|RUST_LOG|PYTHONUNBUFFERED|PYTHONDONTWRITEBYTECODE|'
    r'PYTHONIOENCODING|NODE_ENV|FLUTTER_TEST)=',
  );

  /// Variables that, when already exported (as these usually are), change
  /// which program runs or what it loads even when set on a line of their
  /// own (`EDITOR=x; git commit`).
  static final _exportedRisk = RegExp(
    r'^(PATH|IFS|ENV|BASH_ENV|CDPATH|GLOBIGNORE|PROMPT_COMMAND|PS4|'
    r'SHELLOPTS|BASHOPTS|HOME|SHELL|TMPDIR|ZDOTDIR|EDITOR|VISUAL|PAGER|'
    r'MANPAGER|BROWSER|LESS\w*|LD_\w+|DYLD_\w+|XDG_\w+|GIT_\w+|'
    r'npm_config_\w+|NPM_CONFIG_\w+|NODE_\w+|PYTHON\w*|PERL\w*|RUBY\w*|'
    r'GEM_\w+|BUNDLE_\w+|JAVA_\w+|_JAVA_OPTIONS|JDK_\w+|GRADLE_\w+|'
    r'CARGO_\w+|RUSTC\w*|RUSTFLAGS|GO\w+|SSH_\w+|PUB_\w+|FLUTTER_\w+|'
    r'DART_\w+|\w*_PROXY|\w*_proxy|AWS_\w+|DOCKER_\w+|KUBECONFIG|'
    r'HOMEBREW_\w+|BASH_\w+|ZSH_\w+)(\[[^\]]*\])?\+?=',
  );
  static final _assignment = RegExp(
    r'^[A-Za-z_][A-Za-z0-9_]*(\[[^\]]*\])?\+?=',
  );
  static final _identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
  static final _validName = RegExp(r'^[A-Za-z0-9_./~][A-Za-z0-9_./~+-]*$');
  static final _standaloneRedirect = RegExp(
    r'^(\d*&?>[>|&]?|\d*<>?|\d*<<-?|<<<)$',
  );
  static final _attachedRedirect = RegExp(
    r'^(?:\d*&?>[>|&]?|\d*<>?)(?!\()\S+$',
  );

  /// Whether [word] is `NAME=value` for a variable outside the allowlist.
  /// Used for `NAME=value cmd`, `env NAME=value` and `export NAME=value`,
  /// which put the variable in the program's environment.
  static bool _riskyAssignment(String word) =>
      _assignment.hasMatch(word) && !_harmlessVar.hasMatch(word);

  static final _variableName = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*');

  /// The variable [word] (`NAME=value` or `NAME`) sets.
  static String _nameOf(String word) => _variableName.stringMatch(word)!;

  /// Whether `export`/`declare`... argument [word] puts a variable outside
  /// the allowlist into the environment (`export X=1` or `export X`).
  static bool _riskyDeclaration(String word) =>
      _riskyAssignment(word) ||
      (_identifier.hasMatch(word) && !_harmlessVar.hasMatch('$word='));

  /// Whether git [args] write to a file the arguments name: `--output=f`
  /// and `--output f` (`diff`, `log`, `show`...; git also takes any
  /// unambiguous abbreviation, so every `--out...` counts) and
  /// `format-patch -o dir` / `--output-directory`. `Bash(git diff *)` must
  /// not approve writing an arbitrary file, so these need an exact rule.
  static bool _gitWritesFile(Iterable<({String value, int start})> args) {
    final values = [for (final a in args) a.value];
    final formatPatch = values.contains('format-patch');
    bool shortO(String v) =>
        v.startsWith('-') && !v.startsWith('--') && v.contains('o');
    return values.any(
      (v) => v.startsWith('--out') || (formatPatch && shortO(v)),
    );
  }

  static final _duration = RegExp(r'^\d+(\.\d+)?[smhd]?$');

  /// Where the command that `timeout` at [k] runs starts, so `timeout 60
  /// flutter test` is judged as `flutter test`: a rule for `timeout *` would
  /// allow any program. `null` when it is not in a form read here.
  static int? _afterTimeout(List<({String value, int start})> words, int k) {
    var j = k + 1;
    while (j < words.length && words[j].value.startsWith('-')) {
      final option = words[j].value;
      if (option == '-k' || option == '-s') {
        j += 2;
      } else if (option == '--foreground' ||
          option == '--preserve-status' ||
          option.startsWith('--kill-after=') ||
          option.startsWith('--signal=')) {
        j++;
      } else {
        return null;
      }
    }
    if (j + 1 >= words.length || !_duration.hasMatch(words[j].value)) {
      return null;
    }
    // What follows is an argument, never shell syntax: `timeout 5 X=1 cmd`
    // would run a program named `X=1`.
    final program = words[j + 1].value;
    return _validName.hasMatch(program) && !_prefixes.contains(program)
        ? j + 1
        : null;
  }

  /// Whether [words] after a closing keyword are only redirections, as in
  /// `done < list.txt` (the parser has already recorded their targets).
  static bool _onlyRedirects(Iterable<({String value, int start})> words) {
    var isTarget = false;
    for (final w in words) {
      if (isTarget) {
        isTarget = false;
      } else if (_standaloneRedirect.hasMatch(w.value)) {
        isTarget = true;
      } else if (!_attachedRedirect.hasMatch(w.value)) {
        return false;
      }
    }
    return true;
  }

  /// `null` when the segment runs nothing (keywords only, a loop header).
  static NormalizedShellCommand? normalize(String raw) {
    final words = _words(raw);
    var unsafe = false;
    final variables = <String>{};
    final assignments = <String>[];
    var k = 0;
    while (k < words.length) {
      final w = words[k].value;
      if (_opaqueWords.contains(w)) {
        return (
          text: raw,
          name: '',
          unsafe: true,
          opaque: true,
          variables: const {},
        );
      }
      if (k == 0 && _headers.contains(w)) return null;
      if (_syntaxOnly.contains(w) && _onlyRedirects(words.skip(k + 1))) {
        return null;
      }
      // `command -v x` only looks a program up; it is the command itself.
      if (w == 'command' &&
          k + 1 < words.length &&
          (words[k + 1].value == '-v' || words[k + 1].value == '-V')) {
        break;
      }
      if (w == 'timeout' || w == 'gtimeout') {
        final inner = _afterTimeout(words, k);
        if (inner == null) break;
        k = inner;
        continue;
      }
      if (_prefixes.contains(w)) {
        k++;
        if (w == 'env') {
          while (k < words.length && _assignment.hasMatch(words[k].value)) {
            if (_riskyAssignment(words[k].value)) {
              variables.add(_nameOf(words[k].value));
            }
            k++;
          }
          if (k < words.length && words[k].value.startsWith('-')) {
            unsafe = true;
          }
        }
        continue;
      }
      if (_assignment.hasMatch(w)) {
        assignments.add(w);
        k++;
        continue;
      }
      if (_standaloneRedirect.hasMatch(w)) {
        // Skip the redirect operator and its target word (already recorded in
        // `redirects` by ShellCommandParser).
        k += 2;
        continue;
      }
      if (_attachedRedirect.hasMatch(w)) {
        k++;
        continue;
      }
      break;
    }
    if (k >= words.length) {
      // Assignments on their own only reach programs through variables the
      // environment already exports.
      variables.addAll(assignments.where(_exportedRisk.hasMatch).map(_nameOf));
      return unsafe || variables.isNotEmpty
          ? (
              text: '',
              name: '',
              unsafe: unsafe,
              opaque: false,
              variables: variables,
            )
          : null;
    }
    // `NAME=value cmd` exports NAME to cmd: only allowlisted names are safe.
    variables.addAll(assignments.where(_riskyAssignment).map(_nameOf));
    final name = words[k].value;
    final text = raw.substring(words[k].start).trim();
    if (_declarations.contains(name)) {
      variables.addAll([
        for (final w in words.skip(k + 1))
          if (_riskyDeclaration(w.value)) _nameOf(w.value),
      ]);
    }
    if (name == 'git' && _gitWritesFile(words.skip(k + 1))) unsafe = true;
    if (name == '[' || name == ':') {
      return (
        text: text,
        name: name,
        unsafe: unsafe,
        opaque: false,
        variables: variables,
      );
    }
    if (!_validName.hasMatch(name) || RegExp(r'^\d+$').hasMatch(name)) {
      return (
        text: text,
        name: '',
        unsafe: true,
        opaque: false,
        variables: variables,
      );
    }
    return (
      text: text,
      name: name,
      unsafe: unsafe,
      opaque: false,
      variables: variables,
    );
  }

  /// Splits on unquoted blanks, keeping each word's start offset. A `$(...)`
  /// stays inside its word, so `X=$(ls -d dir)` is one assignment.
  static List<({String value, int start})> _words(String raw) {
    final words = <({String value, int start})>[];
    final buf = StringBuffer();
    var start = -1;
    String? quote;
    var depth = 0;
    for (var j = 0; j < raw.length; j++) {
      final c = raw[j];
      if (quote == null) {
        if (c == r'$' && j + 1 < raw.length && raw[j + 1] == '(') {
          depth++;
          if (start < 0) start = j;
          buf.write(r'$(');
          j++;
          continue;
        }
        if (depth > 0 && c == '(') depth++;
        if (depth > 0 && c == ')') depth--;
      }
      if (quote == null && depth == 0 && (c == ' ' || c == '\t' || c == '\n')) {
        if (start >= 0) words.add((value: buf.toString(), start: start));
        buf.clear();
        start = -1;
        continue;
      }
      if (start < 0) start = j;
      if (quote != null) {
        if (c == quote) {
          quote = null;
        } else {
          buf.write(c);
        }
      } else if (c == "'" || c == '"') {
        quote = c;
      } else if (c == r'\' && j + 1 < raw.length) {
        buf.write(raw[++j]);
      } else {
        buf.write(c);
      }
    }
    if (start >= 0) words.add((value: buf.toString(), start: start));
    return words;
  }
}
