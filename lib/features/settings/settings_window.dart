import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/settings_panel.dart';
import 'package:material_ui/material_ui.dart';

bool _open = false;

/// Opens Settings in its own window over the workspace, the way Mac apps do
/// (⌘,), instead of as a tab that can get lost among the docks. A second
/// request while it is open does nothing.
Future<void> showSettingsWindow(BuildContext context, WorkspaceStore store) {
  if (_open) return Future.value();
  _open = true;
  return showDialog<void>(
    context: context,
    builder: (ctx) => _SettingsWindow(store: store),
  ).whenComplete(() => _open = false);
}

class _SettingsWindow extends StatelessWidget {
  const _SettingsWindow({required this.store});

  final WorkspaceStore store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(24),
      child: SizedBox(
        // A modest window, centered; smaller screens shrink it to fit.
        width: (size.width - 48).clamp(280.0, 560.0),
        height: (size.height - 48).clamp(240.0, 600.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: scheme.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.settings_outlined, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Settings',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Close Settings',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(child: SettingsPanel(store: store)),
          ],
        ),
      ),
    );
  }
}
