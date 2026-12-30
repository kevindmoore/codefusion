import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the file a chat message names in the Files panel, at [line] when it
/// has one. [path] may be shortened; when several files fit, the user picks.
/// [showFiles] brings the Files panel forward.
Future<void> openInFiles(
  BuildContext context,
  WorkspaceStore store,
  String path, {
  int? line,
  required VoidCallback showFiles,
}) async {
  final project = store.selectedProject.value;
  if (project == null) return;
  final dir =
      store.selectedConversation.value?.worktreePath ?? project.rootPath;
  void say(String text) => ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 3)),
    );

  final List<String> found;
  try {
    found = await store.client.findFiles(dir, path);
  } catch (e) {
    if (context.mounted) {
      say(
        '$e'.contains('Unknown method')
            ? 'Restart the Host to open files from the chat.'
            : 'Could not open $path: ${'$e'.replaceFirst('Bad state: ', '')}',
      );
    }
    return;
  }
  if (!context.mounted) return;
  if (found.isEmpty) return say('$path was not found in this project.');
  final file = found.length == 1
      ? found.single
      : await _choose(context, dir, found);
  // The user may have moved to another project meanwhile.
  if (file == null || store.selectedProjectId.value != project.id) return;
  store.fileToShow.value = (path: file, line: line);
  showFiles();
}

Future<String?> _choose(BuildContext context, String dir, List<String> files) =>
    showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Which file?'),
        children: [
          for (final f in files)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, f),
              child: Text(f.startsWith(dir) ? f.substring(dir.length + 1) : f),
            ),
        ],
      ),
    );
