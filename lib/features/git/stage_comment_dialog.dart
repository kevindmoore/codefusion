import 'package:material_ui/material_ui.dart';

/// Asks for a note to add to the commit message while staging files.
class StageCommentDialog extends StatefulWidget {
  const StageCommentDialog({super.key, required this.title});

  final String title;

  @override
  State<StageCommentDialog> createState() => _DialogState();
}

class _DialogState extends State<StageCommentDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLines: 3,
        decoration: const InputDecoration(
          hintText: 'Note to add to commit message...',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
          child: const Text('Stage'),
        ),
      ],
    );
  }
}
