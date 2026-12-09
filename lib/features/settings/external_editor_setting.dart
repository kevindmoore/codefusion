import 'package:codefusion/features/settings/external_editor.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Picks the editor a project's files open in: IntelliJ IDEA, VS Code, or
/// any application the user chooses (Zed, Cursor, Sublime Text, ...).
class ExternalEditorSetting extends StatelessWidget {
  const ExternalEditorSetting({
    super.key,
    required this.project,
    required this.onChanged,
    this.canPickApplication = true,
  });

  /// The editor is chosen per project; nothing to choose without one.
  final Project? project;
  final ValueChanged<String> onChanged;

  /// Only the Mac can browse its own applications; a phone can still
  /// switch between the editors already offered.
  final bool canPickApplication;

  Future<void> _chooseApplication() async {
    final path = await ExternalEditor.pickApplication();
    if (path == null || path.isEmpty) return;
    onChanged(ExternalEditor.forApplication(path));
  }

  @override
  Widget build(BuildContext context) {
    final project = this.project;
    if (project == null) {
      return Text(
        'Select a project to choose the editor its files open in.',
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
    }
    final current = ExternalEditor.toolIdFor(project);
    final choices = [
      ...ExternalEditor.presets.keys,
      if (!ExternalEditor.presets.containsKey(current)) current,
    ];
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            key: ValueKey(current),
            initialValue: current,
            decoration: const InputDecoration(
              labelText: 'Open files in',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              for (final id in choices)
                DropdownMenuItem(
                  value: id,
                  child: Text(ExternalEditor.label(id)),
                ),
            ],
            onChanged: (id) {
              if (id != null && id != current) onChanged(id);
            },
          ),
        ),
        if (canPickApplication) ...[
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: _chooseApplication,
            icon: const Icon(Icons.apps, size: 16),
            label: const Text('Choose Application...'),
          ),
        ],
      ],
    );
  }
}
