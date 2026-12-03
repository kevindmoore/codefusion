import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The raised input box at the bottom of a conversation: attachments on
/// top, the text field, then a bar with the model pickers and actions.
class ConversationComposer extends StatelessWidget {
  const ConversationComposer({
    super.key,
    required this.controller,
    required this.attachedPaths,
    required this.pickers,
    required this.onAttach,
    required this.onRemoveAttachment,
    required this.onSubmit,
    this.compact = false,
  });

  /// Phone layout: the field grows to fewer lines so the transcript keeps
  /// room above it while the keyboard is up.
  final bool compact;
  final TextEditingController controller;
  final List<String> attachedPaths;
  final Widget pickers;
  final VoidCallback onAttach;
  final ValueChanged<String> onRemoveAttachment;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: compact
          ? const EdgeInsets.fromLTRB(8, 4, 8, 8)
          : const EdgeInsets.fromLTRB(12, 4, 12, 12),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (attachedPaths.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final path in attachedPaths)
                    InputChip(
                      avatar: const Icon(Icons.attach_file, size: 12),
                      label: Text(
                        path.split('/').last,
                        style: const TextStyle(fontSize: 11),
                      ),
                      visualDensity: VisualDensity.compact,
                      onDeleted: () => onRemoveAttachment(path),
                    ),
                ],
              ),
            ),
          CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.enter, meta: true):
                  onSubmit,
            },
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: compact ? 4 : 8,
              style: const TextStyle(fontSize: 13, height: 1.5),
              decoration: InputDecoration(
                hintText: 'Assign development work...',
                hintStyle: TextStyle(color: scheme.outline, fontSize: 13),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
              ),
              onSubmitted: (_) => onSubmit(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: pickers),
              IconButton(
                tooltip: 'Attach File',
                icon: Icon(
                  Icons.attach_file,
                  size: 17,
                  color: scheme.onSurfaceVariant,
                ),
                visualDensity: VisualDensity.compact,
                onPressed: onAttach,
              ),
              const SizedBox(width: 4),
              Tooltip(
                message: 'Send (⌘↩)',
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: onSubmit,
                  icon: const Icon(Icons.arrow_upward, size: 15),
                  label: const Text('Send'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
