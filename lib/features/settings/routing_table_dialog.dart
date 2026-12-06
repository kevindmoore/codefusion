import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Edits the Auto routing table: for each kind of work and tier (1 easiest,
/// 4 hardest), which provider and model run and at what effort.
///
/// Returns the full edited table, or `null` if cancelled. The Host stores
/// only the rows that differ from the defaults.
Future<Map<String, List<String>>?> showRoutingTableDialog(
  BuildContext context,
  Map<String, List<String>> saved, {
  required bool allowFable,
  required Map<ProviderKind, List<ModelOption>> modelsByProvider,
}) {
  return showDialog<Map<String, List<String>>>(
    context: context,
    builder: (_) => _RoutingTableDialog(
      saved: saved,
      allowFable: allowFable,
      modelsByProvider: modelsByProvider,
    ),
  );
}

class _RoutingTableDialog extends StatefulWidget {
  const _RoutingTableDialog({
    required this.saved,
    required this.allowFable,
    required this.modelsByProvider,
  });

  final Map<String, List<String>> saved;
  final bool allowFable;
  final Map<ProviderKind, List<ModelOption>> modelsByProvider;

  @override
  State<_RoutingTableDialog> createState() => _RoutingTableDialogState();
}

class _RoutingTableDialogState extends State<_RoutingTableDialog> {
  late Map<String, List<String>> _cells = RoutingCells.effective(widget.saved);

  static const _kindHelp = {
    'question': 'Answers and explanations, no code changes',
    'mechanical': 'Renames, formatting, small known edits',
    'build': 'New features and changes',
    'debug': 'Finding and fixing problems',
    'design': 'Architecture and plans',
  };

  static String _cap(String s) => '${s[0].toUpperCase()}${s.substring(1)}';

  /// Every model the cell can pick, keyed `provider/model`.
  late final Map<String, ({ProviderKind provider, ModelOption option})>
  _choices = {
    for (final MapEntry(key: p, value: models)
        in widget.modelsByProvider.entries)
      for (final m in models)
        // Claude cells use the CLI's model aliases.
        if (p != ProviderKind.claudeCode ||
            RoutingCells.claudeModels.contains(m.id))
          '${p.name}/${m.id}': (provider: p, option: m),
  };

  String _choiceLabel(ProviderKind p, String label) =>
      label.startsWith(p.displayName) ? label : '${p.displayName} · $label';

  List<String> _levelsFor(RoutingTarget t) =>
      _choices['${t.provider.name}/${t.model}']?.option.levels ??
      (t.effort == null ? const [] : RoutingCells.efforts);

  void _set(String kind, int i, RoutingTarget t) {
    setState(() {
      _cells = {
        ..._cells,
        kind: [
          for (var j = 0; j < 4; j++)
            j == i ? RoutingCells.format(t) : _cells[kind]![j],
        ],
      };
    });
  }

  void _pickModel(String kind, int i, RoutingTarget current, String key) {
    final choice = _choices[key];
    if (choice == null) return;
    final levels = choice.option.levels;
    final effort = levels.isEmpty
        ? null
        : levels.contains(current.effort)
        ? current.effort
        : (levels.contains('medium') ? 'medium' : levels.first);
    _set(kind, i, (
      provider: choice.provider,
      model: choice.option.id,
      effort: effort,
    ));
  }

  Widget _cell(String kind, int i) {
    final t = RoutingCells.parse(_cells[kind]![i])!;
    final key = '${t.provider.name}/${t.model}';
    final fableOff =
        t.provider == ProviderKind.claudeCode &&
        t.model == 'fable' &&
        !widget.allowFable;
    final levels = _levelsFor(t);
    const small = TextStyle(fontSize: 12);
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButton<String>(
            value: key,
            isDense: true,
            isExpanded: true,
            items: [
              if (!_choices.containsKey(key))
                DropdownMenuItem(
                  value: key,
                  child: Text(
                    _choiceLabel(t.provider, t.model),
                    style: small,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              for (final MapEntry(key: k, value: c) in _choices.entries)
                DropdownMenuItem(
                  value: k,
                  child: Text(
                    _choiceLabel(c.provider, c.option.label),
                    style: small,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => v == null ? null : _pickModel(kind, i, t, v),
          ),
          if (levels.isNotEmpty)
            DropdownButton<String>(
              value: levels.contains(t.effort) ? t.effort : levels.first,
              isDense: true,
              isExpanded: true,
              items: [
                for (final e in levels)
                  DropdownMenuItem(
                    value: e,
                    child: Text(e, style: small),
                  ),
              ],
              onChanged: (v) => _set(kind, i, (
                provider: t.provider,
                model: t.model,
                effort: v,
              )),
            ),
          if (fableOff)
            Tooltip(
              message: 'Fable is off, so this runs Opus · xhigh',
              child: Text(
                'Opus while Fable off',
                style: TextStyle(
                  fontSize: 10,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(
      fontSize: 11,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    const head = TextStyle(fontWeight: FontWeight.w600, fontSize: 12);
    return AlertDialog(
      title: const Text('Auto routing table'),
      content: SizedBox(
        width: 720,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'The router model sorts each request by kind and tier '
                '(1 easiest, 4 hardest). Each cell picks the provider, model '
                'and effort for that pair. When a turn moves to another '
                'provider, CodeFusion passes it a summary of the '
                'conversation so far.',
                style: muted,
              ),
              const SizedBox(height: 12),
              Table(
                columnWidths: const {0: FlexColumnWidth(1.6)},
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                children: [
                  TableRow(
                    children: [
                      const Text('Kind', style: head),
                      for (var t = 1; t <= 4; t++) Text('Tier $t', style: head),
                    ],
                  ),
                  for (final kind in RoutingCells.kinds)
                    TableRow(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_cap(kind), style: head),
                              Text(_kindHelp[kind]!, style: muted),
                            ],
                          ),
                        ),
                        for (var i = 0; i < 4; i++) _cell(kind, i),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () =>
              setState(() => _cells = RoutingCells.effective(const {})),
          child: const Text('Reset to defaults'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_cells),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
