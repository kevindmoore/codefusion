import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The two ways Auto can classify turns, as a pair of selectable rows.
class RouterBackendChoice extends StatelessWidget {
  const RouterBackendChoice({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final RouterBackend value;
  final ValueChanged<RouterBackend> onChanged;
  final bool enabled;

  static const claudeTitle =
      'Claude Haiku (uses your Claude plan, ~3 s per decision)';
  static const localTitle = 'Local model server';

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _option(
          context,
          RouterBackend.claude,
          claudeTitle,
          'Runs through your signed-in Claude Code. Never an API key.',
        ),
        _option(
          context,
          RouterBackend.local,
          localTitle,
          'An OpenAI-compatible server you run, such as LM Studio or Ollama.',
        ),
      ],
    );
  }

  Widget _option(
    BuildContext context,
    RouterBackend backend,
    String title,
    String subtitle,
  ) {
    final selected = value == backend;
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      key: ValueKey('router-backend-${backend.name}'),
      dense: true,
      contentPadding: EdgeInsets.zero,
      enabled: enabled,
      selected: selected,
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: selected ? scheme.primary : scheme.onSurfaceVariant,
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      onTap: () => onChanged(backend),
    );
  }
}
