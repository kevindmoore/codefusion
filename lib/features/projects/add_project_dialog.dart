import 'dart:async';

import 'package:codefusion/app/di.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/macos_bookmark_service.dart';
import 'package:core/core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showAddProjectDialog(
  BuildContext context,
  WorkspaceStore store, {
  Future<String?> Function()? pickDirectory,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) =>
        _AddProjectDialog(store: store, pickDirectory: pickDirectory),
  );
}

class _AddProjectDialog extends StatefulWidget {
  const _AddProjectDialog({required this.store, this.pickDirectory});

  final WorkspaceStore store;
  final Future<String?> Function()? pickDirectory;

  @override
  State<_AddProjectDialog> createState() => _AddProjectDialogState();
}

class _AddProjectDialogState extends State<_AddProjectDialog> {
  final _pathCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  @override
  void dispose() {
    _pathCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Add Project'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _pathCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Project Directory Path',
                      hintText: '/Users/you/Projects/my_app',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                if (!PlatformInfo.isMobile || widget.pickDirectory != null) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final selected =
                          await (widget.pickDirectory?.call() ??
                              getDirectoryPath(
                                confirmButtonText: 'Select Project',
                                // Shows macOS's New Folder button.
                                canCreateDirectories: true,
                              ));
                      if (selected != null && selected.isNotEmpty) {
                        _pathCtrl.text = selected;
                        if (_nameCtrl.text.trim().isEmpty) {
                          _nameCtrl.text = FileNames.of(selected);
                        }
                        if (widget.pickDirectory == null &&
                            getIt.isRegistered<MacosBookmarkService>()) {
                          unawaited(
                            getIt<MacosBookmarkService>().saveBookmarkForPath(
                              selected,
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.folder_open, size: 16),
                    label: const Text('Browse...'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Display Name (optional)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final path = _pathCtrl.text.trim();
            if (path.isEmpty) return;
            final name = _nameCtrl.text.trim();
            widget.store.addProject(path, name: name.isEmpty ? null : name);
            Navigator.of(context).pop();
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}
