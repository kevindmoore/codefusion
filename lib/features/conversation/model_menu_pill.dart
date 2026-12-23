import 'package:codefusion/features/conversation/provider_display.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The composer's model pill. Its menu lists the provider's current models,
/// with earlier versions in an "Earlier models" submenu.
class ModelMenuPill extends StatelessWidget {
  const ModelMenuPill({
    super.key,
    required this.provider,
    required this.models,
    required this.selected,
    required this.onChanged,
  });

  final ProviderKind provider;
  final List<ModelOption> models;
  final ModelOption selected;
  final ValueChanged<ModelOption> onChanged;

  static const _textStyle = TextStyle(fontSize: 13);

  Widget _check(bool on) =>
      SizedBox(width: 16, child: on ? const Icon(Icons.check, size: 16) : null);

  Widget _item(ModelOption m) => MenuItemButton(
    leadingIcon: _check(m.id == selected.id),
    onPressed: () => onChanged(m),
    child: Text(m.label, style: _textStyle),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (:current, :earlier) = provider.splitEarlier(models);
    return MenuAnchor(
      menuChildren: [
        for (final m in current) _item(m),
        if (earlier.isNotEmpty) ...[
          const Divider(height: 1),
          SubmenuButton(
            leadingIcon: _check(earlier.any((m) => m.id == selected.id)),
            menuChildren: [for (final m in earlier) _item(m)],
            child: const Text('Earlier models', style: _textStyle),
          ),
        ],
      ],
      builder: (context, menu, _) => Material(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => menu.isOpen ? menu.close() : menu.open(),
          child: Container(
            height: 26,
            padding: const EdgeInsets.only(left: 10, right: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 110),
                  child: Text(
                    selected.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: scheme.onSurface),
                  ),
                ),
                Icon(
                  Icons.expand_more,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
