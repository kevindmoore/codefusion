import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The lower half of a permission prompt: what to remember for next time,
/// then the answer buttons, with the deny choices on the left and the allow
/// choices on the right.
///
/// For compound Bash commands (`segmentRules.length > 1`), each command part
/// (e.g. `curl *`, `jq *`) is a chip the user can toggle. Shell navigation
/// (`cd *`) and risky commands start unchecked. The Host offers risky
/// commands such as `rm` only as the exact command (`rm -rf build`), never as
/// `rm *`, so remembering one never approves a different delete.
class PermissionAlwaysButtons extends StatefulWidget {
  const PermissionAlwaysButtons({
    super.key,
    required this.rule,
    this.segmentRules = const [],
    required this.onSelected,
    required this.onDeny,
    required this.onAllowOnce,
  });

  final String rule;
  final List<String> segmentRules;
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
      rule.startsWith('Bash(') && rule.endsWith(')') && !rule.endsWith(' *)');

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
      Wrap(spacing: 8, children: deny),
      Wrap(spacing: 8, children: allow),
    ],
  );

  @override
  State<PermissionAlwaysButtons> createState() =>
      _PermissionAlwaysButtonsState();
}

class _PermissionAlwaysButtonsState extends State<PermissionAlwaysButtons> {
  /// Start unchecked: shell navigation (nothing to remember) and commands
  /// that delete, move or take over things, which are better approved each
  /// time. Unchecked commands still run now; they are just asked about again.
  static const _defaultUnchecked = {
    'cd', 'pushd', 'popd', 'export', 'unset', //
    'rm', 'rmdir', 'mv', 'chmod', 'chown', 'sudo', 'kill', 'killall',
    'pkill', 'dd', 'shred', 'truncate',
  };

  late Set<String> _selectedRules;

  @override
  void initState() {
    super.initState();
    _selectedRules = _initialSelection();
  }

  @override
  void didUpdateWidget(covariant PermissionAlwaysButtons oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rule != widget.rule ||
        oldWidget.segmentRules.length != widget.segmentRules.length) {
      _selectedRules = _initialSelection();
    }
  }

  Set<String> _initialSelection() {
    if (widget.segmentRules.length <= 1) return {widget.rule};
    final nonTrivial = widget.segmentRules
        .where((r) => !_isDefaultUnchecked(r))
        .toSet();
    return nonTrivial.isNotEmpty ? nonTrivial : widget.segmentRules.toSet();
  }

  bool _isDefaultUnchecked(String rule) {
    final desc = PermissionAlwaysButtons.describe(rule);
    final prog = desc.split(RegExp(r'\s+')).first;
    return _defaultUnchecked.contains(prog);
  }

  String _chipLabel(String rule) {
    final desc = PermissionAlwaysButtons.describe(rule);
    return PermissionAlwaysButtons.isExactCommand(rule)
        ? '$desc (only this)'
        : desc;
  }

  Widget _rememberSection(BuildContext context, bool isCompound) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    if (!isCompound) {
      final exact = PermissionAlwaysButtons.isExactCommand(widget.rule);
      return Tooltip(
        message: 'Saved rule: ${widget.rule}',
        child: Text(
          exact
              ? 'Always for this exact command: '
                    '${PermissionAlwaysButtons.describe(widget.rule)}'
              : 'Always for: ${PermissionAlwaysButtons.describe(widget.rule)}',
          style: TextStyle(fontSize: 11, fontFamily: 'monospace', color: muted),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Tooltip(
          message:
              'Checked commands are allowed from now on. Unchecked ones '
              'still run this time and are asked about again next time.',
          child: Text(
            'Remember next time:',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: muted,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final segRule in widget.segmentRules)
              FilterChip(
                label: Text(
                  _chipLabel(segRule),
                  style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                ),
                tooltip: !_selectedRules.contains(segRule)
                    ? 'Runs this time only; asked again next time'
                    : PermissionAlwaysButtons.isExactCommand(segRule)
                    ? 'Only this exact command will be allowed from now on'
                    : 'Will be allowed from now on',
                selected: _selectedRules.contains(segRule),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onSelected: (enabled) {
                  setState(() {
                    if (enabled) {
                      _selectedRules.add(segRule);
                    } else {
                      _selectedRules.remove(segRule);
                    }
                  });
                },
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCompound = widget.segmentRules.length > 1;
    final orderedSelected = isCompound
        ? [
            for (final r in widget.segmentRules)
              if (_selectedRules.contains(r)) r,
          ]
        : [widget.rule];
    final canSave = orderedSelected.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _rememberSection(context, isCompound),
        const SizedBox(height: 10),
        PermissionAlwaysButtons.actionRow(
          deny: [
            TextButton(onPressed: widget.onDeny, child: const Text('Deny')),
            Tooltip(
              message: isCompound && orderedSelected.length > 1
                  ? 'Denies this exact command only. Select one command to '
                        'deny that tool everywhere.'
                  : 'Saved rule: ${orderedSelected.firstOrNull ?? widget.rule}',
              child: OutlinedButton(
                onPressed: canSave
                    ? () => widget.onSelected(
                        false,
                        PermissionRemember.broad,
                        orderedSelected,
                      )
                    : null,
                child: const Text('Always Deny'),
              ),
            ),
          ],
          allow: [
            OutlinedButton(
              onPressed: widget.onAllowOnce,
              child: const Text('Allow Once'),
            ),
            Tooltip(
              message: isCompound
                  ? 'Runs the whole command now and remembers only the '
                        'checked commands.'
                  : 'Runs now and allows '
                        '${PermissionAlwaysButtons.describe(widget.rule)} '
                        'from now on.',
              child: FilledButton(
                onPressed: canSave
                    ? () => widget.onSelected(
                        true,
                        PermissionRemember.broad,
                        orderedSelected,
                      )
                    : null,
                child: Text(
                  isCompound
                      ? 'Allow & remember ${orderedSelected.length}'
                      : 'Always Allow',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
