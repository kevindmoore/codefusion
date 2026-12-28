import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/conversation/permission_exact_rule_card.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The lower half of a permission prompt: what "Always allow" will remember,
/// then three answers: `Deny ▾` (with "Always deny" in its menu), `Allow
/// once` and `Always allow`.
///
/// Only commands that still need approval are offered. When there are
/// several, each is a chip the user can toggle; risky ones (`rm`, `mv`...)
/// start unchecked. Commands saved rules already allow are listed in one
/// muted line ([alreadyAllowed]) so it is clear what is new.
class PermissionAlwaysButtons extends StatefulWidget {
  const PermissionAlwaysButtons({
    super.key,
    required this.rule,
    this.segmentRules = const [],
    this.alreadyAllowed = const [],
    required this.onSelected,
    required this.onDeny,
    required this.onAllowOnce,
  });

  final String rule;
  final List<String> segmentRules;
  final List<String> alreadyAllowed;
  final void Function(
    bool allow,
    PermissionRemember remember,
    List<String> rules,
  )
  onSelected;
  final VoidCallback onDeny;
  final VoidCallback onAllowOnce;

  /// `Bash(ls *)` reads as `ls *`; other rules are shown as they are.
  static String describe(String rule) =>
      rule.startsWith('Bash(') && rule.endsWith(')')
      ? rule.substring(5, rule.length - 1)
      : rule;

  /// Whether [rule] covers only one exact command (`Bash(rm -rf build)`)
  /// rather than a program with any arguments (`Bash(ls *)`).
  static bool isExactCommand(String rule) =>
      rule.startsWith('Bash(') && rule.endsWith(')') && !rule.endsWith('*)');

  /// Whether [rule] is long, multi-line, or compound and should be shown as a
  /// structured breakdown rather than a single-line truncated chip.
  static bool isLongExactRule(String rule) =>
      isExactCommand(rule) &&
      PermissionExactRuleCard.shouldExpand(describe(rule));

  /// The answer buttons: [deny] on the left, [allow] on the right. On a
  /// narrow screen the allow group wraps below the deny group.
  static Widget actionRow({
    required List<Widget> deny,
    required List<Widget> allow,
  }) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    runSpacing: 8,
    children: [
      Wrap(
        spacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: deny,
      ),
      Wrap(spacing: 8, children: allow),
    ],
  );

  @override
  State<PermissionAlwaysButtons> createState() =>
      _PermissionAlwaysButtonsState();
}

class _PermissionAlwaysButtonsState extends State<PermissionAlwaysButtons> {
  /// Start unchecked: commands that delete or take over things, which are
  /// better approved each time. Unchecked commands still run now; they are
  /// just asked about again.
  static const _defaultUnchecked = {
    'cd', 'pushd', 'popd', 'export', 'unset', //
    'rm', 'rmdir', 'chown', 'sudo', 'killall',
    'pkill', 'dd', 'shred', 'truncate',
  };

  late Set<String> _selected;

  /// Shell prompts list each new command as a chip, even when there is only
  /// one, so it is always clear what "Always allow" saves and it can be
  /// unchecked. Other tools (file edits, web fetches) show one line.
  bool get _isCompound => _rules.any((r) => r.startsWith('Bash('));

  List<String> get _rules =>
      widget.segmentRules.isNotEmpty ? widget.segmentRules : [widget.rule];

  @override
  void initState() {
    super.initState();
    _selected = _initialSelection();
  }

  @override
  void didUpdateWidget(covariant PermissionAlwaysButtons oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rule != widget.rule ||
        oldWidget.segmentRules.length != widget.segmentRules.length) {
      _selected = _initialSelection();
    }
  }

  Set<String> _initialSelection() {
    if (!_isCompound) return {widget.rule};
    final safe = _rules.where((r) => !_isRisky(r)).toSet();
    return safe.isNotEmpty ? safe : _rules.toSet();
  }

  bool _isRisky(String rule) => _defaultUnchecked.contains(
    PermissionAlwaysButtons.describe(rule).split(RegExp(r'\s+')).first,
  );

  /// The rules "Always allow" / "Always deny" save, in command order.
  List<String> get _chosen => _isCompound
      ? [
          for (final r in _rules)
            if (_selected.contains(r)) r,
        ]
      : [widget.rule];

  String _label(String rule) {
    final desc = PermissionAlwaysButtons.describe(rule);
    if (rule.startsWith('Edit(')) {
      return 'files in ${rule.substring(5, rule.length - 1)}';
    }
    return PermissionAlwaysButtons.isExactCommand(rule)
        ? '$desc (only this)'
        : desc;
  }

  String _chipTooltip(String rule, bool selected) {
    final desc = PermissionAlwaysButtons.describe(rule);
    final what = PermissionAlwaysButtons.isExactCommand(rule)
        ? 'exactly "$desc"'
        : desc.endsWith('=*')
        ? 'setting ${desc.substring(0, desc.length - 2)} to any value'
        : !rule.startsWith('Bash(')
        ? desc
        : '${desc.replaceAll(RegExp(r' \*$'), '')} with any arguments';
    return selected
        ? 'Allowed from now on: $what'
        : 'Not remembered: runs this time, asked again next time';
  }

  Widget _rememberLine(TextStyle muted) {
    if (!_isCompound) {
      final exact = PermissionAlwaysButtons.isExactCommand(widget.rule);
      return Tooltip(
        message: 'Saved rule: ${widget.rule}',
        child: Text.rich(
          TextSpan(
            text: exact
                ? 'Always allow remembers this exact command'
                : 'Always allow remembers ',
            children: [
              if (!exact)
                TextSpan(
                  text: PermissionAlwaysButtons.describe(widget.rule),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontFamilyFallback: monoFallback,
                  ),
                ),
            ],
          ),
          style: muted,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    final shortRules = [
      for (final r in _rules)
        if (!PermissionAlwaysButtons.isLongExactRule(r)) r,
    ];
    final longRules = [
      for (final r in _rules)
        if (PermissionAlwaysButtons.isLongExactRule(r)) r,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Tooltip(
              message:
                  'Checked commands are allowed from now on. Unchecked ones still '
                  'run this time and are asked about again next time.',
              child: Text(
                _rules.length == 1
                    ? 'Always allow will remember:'
                    : 'Always allow will remember the checked ones:',
                style: muted,
              ),
            ),
            for (final rule in shortRules)
              FilterChip(
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Text(
                    _label(rule),
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      fontFamilyFallback: monoFallback,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                tooltip: _chipTooltip(rule, _selected.contains(rule)),
                selected: _selected.contains(rule),
                showCheckmark: true,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onSelected: (on) => setState(() {
                  on ? _selected.add(rule) : _selected.remove(rule);
                }),
              ),
          ],
        ),
        for (final rule in longRules) ...[
          const SizedBox(height: 6),
          PermissionExactRuleCard(
            command: PermissionAlwaysButtons.describe(rule),
            alreadyAllowed: widget.alreadyAllowed,
            selected: _selected.contains(rule),
            onChanged: (on) => setState(() {
              on ? _selected.add(rule) : _selected.remove(rule);
            }),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 11, color: scheme.onSurfaceVariant);
    final chosen = _chosen;
    final canSave = chosen.isNotEmpty;
    final denyAlwaysLabel = chosen.length > 1
        ? 'Always deny the ${chosen.length} checked commands'
        : 'Always deny ${PermissionAlwaysButtons.describe(chosen.firstOrNull ?? widget.rule)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _rememberLine(muted),
        if (widget.alreadyAllowed.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.check_circle_outline, size: 13, color: scheme.primary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Already allowed: ${widget.alreadyAllowed.join(', ')}',
                  style: muted,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        PermissionAlwaysButtons.actionRow(
          deny: [
            TextButton(onPressed: widget.onDeny, child: const Text('Deny')),
            PopupMenuButton<void>(
              key: const ValueKey('deny-menu'),
              tooltip: 'More deny options',
              enabled: canSave,
              icon: const Icon(Icons.expand_more, size: 18),
              padding: EdgeInsets.zero,
              itemBuilder: (_) => [
                PopupMenuItem<void>(
                  onTap: () => widget.onSelected(
                    false,
                    PermissionRemember.broad,
                    chosen,
                  ),
                  child: Text(denyAlwaysLabel),
                ),
              ],
            ),
          ],
          allow: [
            OutlinedButton(
              onPressed: widget.onAllowOnce,
              child: const Text('Allow once'),
            ),
            Tooltip(
              message: _isCompound
                  ? 'Runs the whole command now and remembers the '
                        '${chosen.length} checked command'
                        '${chosen.length == 1 ? '' : 's'}.'
                  : 'Runs now and allows '
                        '${PermissionAlwaysButtons.describe(widget.rule)} '
                        'from now on.',
              child: FilledButton(
                onPressed: canSave
                    ? () => widget.onSelected(
                        true,
                        PermissionRemember.broad,
                        chosen,
                      )
                    : null,
                child: const Text('Always allow'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
