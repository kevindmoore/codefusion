import 'package:codefusion/app/app_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Breaks a long or compound exact `Bash(...)` rule into a clear summary of
/// which new command(s) are being allowed plus each step on its own line.
class PermissionExactRuleCard extends StatefulWidget {
  const PermissionExactRuleCard({
    super.key,
    required this.command,
    required this.alreadyAllowed,
    required this.selected,
    required this.onChanged,
  });

  /// The command string inside `Bash(...)`.
  final String command;
  final List<String> alreadyAllowed;
  final bool selected;
  final ValueChanged<bool> onChanged;

  static const _collapsedSteps = 4;

  /// Whether an exact command string is long, multi-line, or compound and
  /// should use this structured card rather than a 1-line chip.
  static bool shouldExpand(String command) =>
      command.length > 60 ||
      command.contains('\n') ||
      command.contains('&&') ||
      command.contains('||') ||
      command.contains(' | ') ||
      command.contains('; ');

  /// Splits a shell command into readable steps along top-level `&&`, `||`,
  /// `|`, `;`, and newlines. Separators inside quotes, backticks and `$(...)`
  /// don't split, and a heredoc body (`cat > f <<'EOF' ... EOF`) is file
  /// text, not commands: it stays with the step that writes it, shown as a
  /// line count.
  static List<String> splitCommandSteps(String command) {
    final steps = <String>[];
    final buf = StringBuffer();
    String? quote;
    var escaped = false;
    var substitutionDepth = 0;
    final heredocs = <({String delimiter, bool stripTabs})>[];
    void flush() {
      final s = buf.toString().trim();
      if (s.isNotEmpty) steps.add(s);
      buf.clear();
    }

    /// Reads `<<[-]WORD` starting at [at] (the first `<`); returns the index
    /// after the word, or -1 if there is no delimiter.
    int readHeredocStart(int at) {
      var j = at + 2;
      final stripTabs = j < command.length && command[j] == '-';
      if (stripTabs) j++;
      while (j < command.length && (command[j] == ' ' || command[j] == '\t')) {
        j++;
      }
      final word = StringBuffer();
      while (j < command.length && !' \t\n;&|<>()'.contains(command[j])) {
        final c = command[j];
        if (c == "'" || c == '"') {
          final end = command.indexOf(c, j + 1);
          if (end < 0) return -1;
          word.write(command.substring(j + 1, end));
          j = end + 1;
        } else if (c == r'\' && j + 1 < command.length) {
          word.write(command[j + 1]);
          j += 2;
        } else {
          word.write(c);
          j++;
        }
      }
      if (word.isEmpty) return -1;
      heredocs.add((delimiter: word.toString(), stripTabs: stripTabs));
      return j;
    }

    /// Skips the bodies of pending heredocs starting at [from] (just after
    /// the newline that ends their command line); returns the next index.
    int skipHeredocBodies(int from) {
      var j = from;
      for (final doc in heredocs) {
        var lines = 0;
        while (j < command.length) {
          var end = command.indexOf('\n', j);
          if (end < 0) end = command.length;
          var line = command.substring(j, end);
          j = end < command.length ? end + 1 : end;
          if (line.endsWith('\r')) line = line.substring(0, line.length - 1);
          if (doc.stripTabs) line = line.replaceFirst(RegExp(r'^\t+'), '');
          if (line == doc.delimiter) break;
          lines++;
        }
        if (steps.isNotEmpty) {
          final label = lines == 1 ? '1 line' : '$lines lines';
          steps[steps.length - 1] =
              '${steps.last} … ($label of text) ${doc.delimiter}';
        }
      }
      heredocs.clear();
      return j;
    }

    for (var i = 0; i < command.length; i++) {
      final ch = command[i];
      if (escaped) {
        buf.write(ch);
        escaped = false;
        continue;
      }
      if (ch == r'\' && quote != "'") {
        buf.write(ch);
        escaped = true;
        continue;
      }
      if (quote != null) {
        buf.write(ch);
        if (ch == quote) quote = null;
        continue;
      }
      if (ch == "'" || ch == '"' || ch == '`') {
        quote = ch;
        buf.write(ch);
        continue;
      }
      if (ch == r'$' && i + 1 < command.length && command[i + 1] == '(') {
        substitutionDepth++;
        buf.write(r'$(');
        i++;
        continue;
      }
      if (substitutionDepth > 0) {
        if (ch == '(') substitutionDepth++;
        if (ch == ')') substitutionDepth--;
        buf.write(ch);
        continue;
      }
      if (command.startsWith('<<<', i)) {
        // A here-string: the text is on this line, nothing to skip.
        buf.write('<<<');
        i += 2;
        continue;
      }
      if (command.startsWith('<<', i)) {
        final after = readHeredocStart(i);
        if (after > 0) {
          buf.write(command.substring(i, after));
          i = after - 1;
          continue;
        }
      }
      if (ch == '\n') {
        flush();
        if (heredocs.isNotEmpty) i = skipHeredocBodies(i + 1) - 1;
        continue;
      }
      if (ch == ';') {
        flush();
        continue;
      }
      if ((ch == '&' || ch == '|') &&
          i + 1 < command.length &&
          command[i + 1] == ch) {
        flush();
        buf.write('$ch$ch ');
        i++;
        while (i + 1 < command.length && command[i + 1] == ' ') {
          i++;
        }
        continue;
      }
      if (ch == '|') {
        flush();
        buf.write('| ');
        while (i + 1 < command.length && command[i + 1] == ' ') {
          i++;
        }
        continue;
      }
      buf.write(ch);
    }
    flush();
    return steps.isEmpty ? [command.trim()] : steps;
  }

  static const _harmless = {
    'cd',
    'pushd',
    'popd',
    'true',
    'false',
    'test',
    '[',
    'sleep',
    'wait',
    'break',
    'continue',
  };

  static const _syntaxOnly = {
    'fi',
    'done',
    'esac',
    '}',
    ')',
    'then',
    'else',
    'do',
  };

  static const _prefixes = {
    'if',
    'elif',
    'then',
    'else',
    'do',
    'while',
    'until',
    'time',
    'nohup',
    'exec',
    'command',
    'builtin',
    'env',
    '!',
    '{',
  };

  static final _standaloneRedirect = RegExp(
    r'^(\d*&?>[>|&]?|\d*<>?|\d*<<-?|<<<)$',
  );
  static final _attachedRedirect = RegExp(
    r'^(?:\d*&?>[>|&]?|\d*<>?)(?!\()\S+$',
  );
  static final _windowsDrivePath = RegExp(r'^[A-Za-z]:[\\/]');
  static final _assignment = RegExp(
    r'^[A-Za-z_][A-Za-z0-9_]*(\[[^\]]*\])?\+?=',
  );

  /// Extracts the executable name from one split step (stripping connectors,
  /// subshell parens, shell keywords, env assignments, and leading redirects).
  /// Returns `''` for syntax-only steps.
  static String programName(String step) {
    var trimmed = step.replaceFirst(RegExp(r'^(&&|\|\||\||;)\s*'), '').trim();
    // Strip leading subshell / group tokens like `(cd ...` or `{ echo ...`.
    while (trimmed.startsWith('(') || trimmed.startsWith('{')) {
      trimmed = trimmed.substring(1).trimLeft();
    }
    if (trimmed.isEmpty) return '';
    final tokens = trimmed.split(RegExp(r'\s+'));
    var k = 0;
    String? firstAssignment;
    while (k < tokens.length) {
      var w = tokens[k];
      while (w.startsWith('(') || w.startsWith('{')) {
        w = w.substring(1);
      }
      if (w.isEmpty) {
        k++;
        continue;
      }
      if (_syntaxOnly.contains(w) && k == tokens.length - 1) return '';
      if (_prefixes.contains(w)) {
        k++;
        continue;
      }
      if (_standaloneRedirect.hasMatch(w)) {
        k += 2;
        continue;
      }
      if (_attachedRedirect.hasMatch(w)) {
        k++;
        continue;
      }
      if (_assignment.hasMatch(w)) {
        firstAssignment ??= '${w.split('=').first}=...';
        k++;
        continue;
      }
      // Strip trailing `)` / `}` from a bare command inside a subshell, e.g. `pwd)`.
      w = w.replaceFirst(RegExp(r'[)}]+$'), '');
      // `C:\Program Files\Git\bin\git.exe` (Windows); otherwise `\` is a
      // shell escape, not a separator.
      if (_windowsDrivePath.hasMatch(w)) return w.split(RegExp(r'[/\\]')).last;
      return w.split('/').last;
    }
    return firstAssignment ?? '';
  }

  /// Whether [program] is a harmless shell navigation/control builtin.
  static bool isHarmless(String program) => _harmless.contains(program);

  /// Whether [program] is a bare local variable assignment (`B=...`).
  static bool isAssignment(String program) => program.endsWith('=...');

  /// Extracts the program names from [steps] not in [alreadyAllowed] and not
  /// harmless builtins or bare variable assignments, so the user can see at a
  /// glance which command(s) actually require approval.
  static List<String> newCommandNames(
    List<String> steps,
    List<String> alreadyAllowed,
  ) {
    final allowed = alreadyAllowed.toSet();
    final names = <String>[];
    for (final step in steps) {
      final name = programName(step);
      if (name.isEmpty || _harmless.contains(name) || isAssignment(name)) {
        continue;
      }
      if (!allowed.contains(name) && !names.contains(name)) {
        names.add(name);
      }
    }
    return names;
  }

  @override
  State<PermissionExactRuleCard> createState() =>
      _PermissionExactRuleCardState();
}

class _PermissionExactRuleCardState extends State<PermissionExactRuleCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final steps = PermissionExactRuleCard.splitCommandSteps(widget.command);
    final newNames = PermissionExactRuleCard.newCommandNames(
      steps,
      widget.alreadyAllowed,
    );
    final summary = newNames.isEmpty
        ? 'Exact command'
        : newNames.length == 1
        ? 'Allowing: ${newNames.single}'
        : 'Allowing: ${newNames.join(', ')}';
    final hasMore = steps.length > PermissionExactRuleCard._collapsedSteps;
    final visibleSteps = hasMore && !_expanded
        ? steps.take(PermissionExactRuleCard._collapsedSteps).toList()
        : steps;

    return Container(
      decoration: BoxDecoration(
        color: widget.selected
            ? scheme.secondaryContainer.withValues(alpha: 0.45)
            : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: widget.selected
              ? scheme.primary.withValues(alpha: 0.5)
              : scheme.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => widget.onChanged(!widget.selected),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: Checkbox(
                      value: widget.selected,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onChanged: (v) => widget.onChanged(v ?? false),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: summary,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface,
                            ),
                          ),
                          TextSpan(
                            text: '  (this exact command only)',
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final step in visibleSteps)
                      _StepRow(
                        step: step,
                        allowedSet: widget.alreadyAllowed.toSet(),
                      ),
                    if (hasMore)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            minimumSize: const Size(0, 22),
                            textStyle: const TextStyle(fontSize: 11),
                          ),
                          onPressed: () =>
                              setState(() => _expanded = !_expanded),
                          child: Text(
                            _expanded
                                ? 'Show fewer steps'
                                : 'Show all ${steps.length} steps',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step, required this.allowedSet});

  final String step;
  final Set<String> allowedSet;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final program = PermissionExactRuleCard.programName(step);
    final isAllowed = program.isNotEmpty && allowedSet.contains(program);
    final isHarmless =
        program.isNotEmpty && PermissionExactRuleCard.isHarmless(program);
    final isVar =
        program.isNotEmpty && PermissionExactRuleCard.isAssignment(program);
    final muted = isAllowed || isHarmless || isVar;
    final (tag, tagColor, tagBg) = isAllowed
        ? ('allowed', scheme.onSurfaceVariant, scheme.surfaceContainerHighest)
        : isHarmless
        ? ('builtin', scheme.onSurfaceVariant, scheme.surfaceContainerHighest)
        : isVar
        ? ('var', scheme.onSurfaceVariant, scheme.surfaceContainerHighest)
        : program.isNotEmpty
        ? ('new', scheme.onPrimaryContainer, scheme.primaryContainer)
        : (null, null, null);

    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              step,
              style: TextStyle(
                fontSize: 11,
                fontFamily: 'monospace',
                fontFamilyFallback: monoFallback,
                height: 1.35,
                color: muted ? scheme.onSurfaceVariant : scheme.onSurface,
              ),
            ),
          ),
          if (tag != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: tagBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                tag,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: tagColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
