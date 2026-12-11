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
  /// `|`, `;`, and newlines (ignoring separators inside quotes).
  static List<String> splitCommandSteps(String command) {
    final steps = <String>[];
    final buf = StringBuffer();
    String? quote;
    var escaped = false;
    void flush() {
      final s = buf.toString().trim();
      if (s.isNotEmpty) steps.add(s);
      buf.clear();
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
      if (ch == "'" || ch == '"') {
        quote = ch;
        buf.write(ch);
        continue;
      }
      if (ch == '\n' || ch == ';') {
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
