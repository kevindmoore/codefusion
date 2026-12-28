import 'package:material_ui/material_ui.dart';

class RenameTitleDialog extends StatefulWidget {
  const RenameTitleDialog({
    super.key,
    required this.dialogTitle,
    required this.initialTitle,
    required this.onSave,
  });

  final String dialogTitle;
  final String initialTitle;
  final ValueChanged<String> onSave;

  @override
  State<RenameTitleDialog> createState() => _RenameTitleDialogState();
}

class _RenameTitleDialogState extends State<RenameTitleDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    // Selected, so typing replaces the old name.
    _controller = TextEditingController.fromValue(
      TextEditingValue(
        text: widget.initialTitle,
        selection: TextSelection(
          baseOffset: 0,
          extentOffset: widget.initialTitle.length,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.dialogTitle),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Title',
          border: OutlineInputBorder(),
          isDense: true,
        ),
        onSubmitted: (v) {
          final trimmed = v.trim();
          if (trimmed.isNotEmpty) {
            widget.onSave(trimmed);
            Navigator.of(context).pop();
          }
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final trimmed = _controller.text.trim();
            if (trimmed.isEmpty) return;
            widget.onSave(trimmed);
            Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
