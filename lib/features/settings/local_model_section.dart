import 'package:codefusion/app/platform_info.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The "Local model" part of the router settings: which OpenCode model runs
/// small Auto turns on this Mac, and which kind/tier cells it takes.
class LocalModelSection extends StatefulWidget {
  const LocalModelSection({
    super.key,
    required this.localModel,
    required this.localCells,
    required this.onChanged,
    required this.findModels,
    this.enabled = true,
  });

  /// OpenCode id, or empty for off.
  final String localModel;
  final List<String> localCells;
  final void Function(String localModel, List<String> localCells) onChanged;

  /// Asks the Host for OpenCode models the router's server can run.
  final Future<({List<String> models, String? error})> Function() findModels;
  final bool enabled;

  @override
  State<LocalModelSection> createState() => _LocalModelSectionState();
}

class _LocalModelSectionState extends State<LocalModelSection> {
  List<String>? _found;
  String? _error;
  bool _finding = false;

  Future<void> _find() async {
    setState(() {
      _finding = true;
      _error = null;
    });
    try {
      final res = await widget.findModels();
      if (!mounted) return;
      setState(() {
        _found = res.models;
        _error = res.error;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _finding = false);
    }
  }

  void _toggle(String cell, bool on) {
    final cells = [
      for (final c in widget.localCells)
        if (c != cell) c,
      if (on) cell,
    ];
    widget.onChanged(widget.localModel, cells);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const dense = InputDecoration(border: OutlineInputBorder(), isDense: true);
    final model = widget.localModel;
    final options = {...?_found, if (model.isNotEmpty) model}.toList();
    final small = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Local model',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        const SizedBox(height: 4),
        Text(
          'Small turns run on a model on this ${PlatformInfo.computer} through OpenCode, so they '
          'use no plan allowance. Pick a large coding model here and a '
          'small, fast one as the router model above. If the server '
          "doesn't have it when a turn starts, Auto uses the routing table.",
          style: small,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                key: ValueKey(options.join('|')),
                initialValue: model,
                isExpanded: true,
                decoration: dense.copyWith(labelText: 'Local model'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Off')),
                  for (final m in options)
                    DropdownMenuItem(value: m, child: Text(m)),
                ],
                onChanged: widget.enabled
                    ? (v) => widget.onChanged(v ?? '', widget.localCells)
                    : null,
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: widget.enabled && !_finding ? _find : null,
              child: const Text('Find local models'),
            ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _error!,
              style: TextStyle(fontSize: 12, color: scheme.error),
            ),
          )
        else if (_found != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('${_found!.length} local models found', style: small),
          ),
        if (model.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Runs locally (tier 1 = smallest):', style: small),
          for (final kind in RoutingCells.kinds)
            Row(
              children: [
                SizedBox(
                  width: 90,
                  child: Text(kind, style: const TextStyle(fontSize: 12)),
                ),
                for (var tier = 1; tier <= 4; tier++)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: FilterChip(
                      label: Text('$tier'),
                      visualDensity: VisualDensity.compact,
                      selected: widget.localCells.contains('$kind:$tier'),
                      onSelected: widget.enabled
                          ? (on) => _toggle('$kind:$tier', on)
                          : null,
                    ),
                  ),
              ],
            ),
        ],
      ],
    );
  }
}
