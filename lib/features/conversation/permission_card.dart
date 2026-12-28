import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/conversation/permission_always_buttons.dart';
import 'package:codefusion/features/conversation/permission_exact_rule_card.dart';
import 'package:codefusion/features/conversation/permission_summary.dart';
import 'package:codefusion/features/home/state/pending_permission.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// A permission prompt: what the agent wants to do, the command or file in
/// its own box, then what to remember and the answers.
class PermissionCard extends StatelessWidget {
  const PermissionCard({
    super.key,
    required this.permission,
    required this.onDeny,
    required this.onAllowOnce,
    required this.onAllowAlways,
    this.onRemember,
  });

  final PendingPermission permission;
  final VoidCallback onDeny;
  final VoidCallback onAllowOnce;

  /// Approves every request in this project. Shown only when the Host
  /// sent no rules to save ([onRemember] cannot be offered).
  final VoidCallback onAllowAlways;

  /// Saves the answer as the selected Host rules ([PermissionRemember.broad]).
  final void Function(
    bool allow,
    PermissionRemember remember,
    List<String> rules,
  )?
  onRemember;

  /// Which part of a longer command is the reason for asking, so a line that
  /// starts with an allowed `cat` does not look like `cat` asking again.
  String? get _reason {
    if (permission.toolName != 'Bash') return null;
    final note = permission.note;
    if (permission.onceOnly) {
      return note == null
          ? 'This one can only be allowed once.'
          : 'Can only be allowed once: $note.';
    }
    final names = {
      if (permission.alreadyAllowed.isNotEmpty || note != null)
        for (final r in permission.segmentRules)
          r.startsWith('Bash(')
              ? PermissionAlwaysButtons.describe(r)
                    .split(RegExp(r'\s+|='))
                    .first
              : 'a file outside the project',
    };
    return [
      if (names.isNotEmpty) 'Asking because of: ${names.join(', ')}',
      if (note != null) 'Will ask again: $note',
    ].join('. ').nullIfEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final summary = PermissionSummary.fromPermission(
      permission.toolName,
      permission.description,
    );
    // A title guessed from one part ("Inspect Git status") misdescribes a
    // line that runs several commands; count the actual steps in the command.
    final ruleParts =
        permission.segmentRules.length + permission.alreadyAllowed.length;
    final stepCount = permission.toolName == 'Bash'
        ? PermissionExactRuleCard.splitCommandSteps(summary.detail).length
        : 0;
    final parts = stepCount > ruleParts ? stepCount : ruleParts;
    final title = permission.toolName == 'Bash' && parts > 1
        ? 'Run $parts commands'
        : summary.title;
    final rule = permission.broadRule ?? permission.exactRule;
    final remember = onRemember;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      elevation: 0,
      color: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.tertiary.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.shield_outlined, size: 16, color: scheme.tertiary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (_reason case final reason?) ...[
              const SizedBox(height: 4),
              Text(
                reason,
                style: TextStyle(fontSize: 12, color: scheme.tertiary),
              ),
            ],
            const SizedBox(height: 8),
            PermissionCommandBox(text: summary.detail),
            const SizedBox(height: 10),
            if (rule != null && remember != null && !permission.onceOnly)
              PermissionAlwaysButtons(
                rule: rule,
                segmentRules: permission.segmentRules,
                alreadyAllowed: permission.alreadyAllowed,
                onSelected: remember,
                onDeny: onDeny,
                onAllowOnce: onAllowOnce,
              )
            else
              PermissionAlwaysButtons.actionRow(
                deny: [
                  TextButton(onPressed: onDeny, child: const Text('Deny')),
                ],
                allow: [
                  OutlinedButton(
                    onPressed: onAllowOnce,
                    child: const Text('Allow once'),
                  ),
                  if (!permission.onceOnly)
                    FilledButton(
                      onPressed: onAllowAlways,
                      child: const Text('Allow for this project'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

/// The command (or file) a prompt is about, in a quiet monospace box. Long
/// commands show four lines with a "Show all" toggle.
class PermissionCommandBox extends StatefulWidget {
  const PermissionCommandBox({super.key, required this.text});

  final String text;

  static const collapsedLines = 4;

  @override
  State<PermissionCommandBox> createState() => _PermissionCommandBoxState();
}

class _PermissionCommandBoxState extends State<PermissionCommandBox> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const style = TextStyle(
      fontSize: 12,
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
      height: 1.35,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter =
            TextPainter(
              text: TextSpan(text: widget.text, style: style),
              maxLines: PermissionCommandBox.collapsedLines,
              textDirection: TextDirection.ltr,
            )..layout(
              maxWidth: (constraints.maxWidth - 20).clamp(0, double.infinity),
            );
        final long = painter.didExceedMaxLines;
        return Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (long && !_expanded)
                Text(
                  widget.text,
                  style: style,
                  maxLines: PermissionCommandBox.collapsedLines,
                  overflow: TextOverflow.ellipsis,
                )
              else
                SelectableText(widget.text, style: style),
              if (long)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      textStyle: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () => setState(() => _expanded = !_expanded),
                    child: Text(_expanded ? 'Show less' : 'Show all'),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
