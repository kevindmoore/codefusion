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
    this.onQueue,
    this.queued = const [],
    this.onRemoveQueued,
    this.compact = false,
  });

  /// Sends the message after the running turn finishes. Null when nothing
  /// is running, since Send already does that.
  final VoidCallback? onQueue;

  /// Messages already waiting for the running turn to end.
  final List<String> queued;
  final ValueChanged<int>? onRemoveQueued;

  /// Phone layout: the field grows to fewer lines so the transcript keeps
  /// room above it while the keyboard is up.
  final bool compact;
  final TextEditingController controller;
  final List<String> attachedPaths;
  final Widget pickers;

  /// `null` while an attachment uploads; the button shows a spinner.
  final VoidCallback? onAttach;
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
          if (queued.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (var i = 0; i < queued.length; i++)
                    InputChip(
                      avatar: const Icon(Icons.schedule, size: 12),
                      label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: Text(
                          'Queued: ${queued[i]}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                      tooltip: queued[i],
                      visualDensity: VisualDensity.compact,
                      onDeleted: onRemoveQueued == null
                          ? null
                          : () => onRemoveQueued!(i),
                    ),
                ],
              ),
            ),
          CallbackShortcuts(
            bindings: {
              // Enter alone adds a line; these send. Ctrl works on every
              // platform, and the numpad Enter counts too.
              for (final key in [
                LogicalKeyboardKey.enter,
                LogicalKeyboardKey.numpadEnter,
              ])
                for (final send in [
                  SingleActivator(key, meta: true),
                  SingleActivator(key, control: true),
                ])
                  send: onSubmit,
              if (onQueue != null)
                for (final key in [
                  LogicalKeyboardKey.enter,
                  LogicalKeyboardKey.numpadEnter,
                ])
                  for (final queue in [
                    SingleActivator(key, meta: true, shift: true),
                    SingleActivator(key, control: true, shift: true),
                  ])
                    queue: onQueue!,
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
                tooltip: onAttach == null ? 'Uploading…' : 'Attach File',
                icon: onAttach == null
                    ? const SizedBox.square(
                        dimension: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.attach_file,
                        size: 17,
                        color: scheme.onSurfaceVariant,
                      ),
                visualDensity: VisualDensity.compact,
                onPressed: onAttach,
              ),
              const SizedBox(width: 4),
              if (onQueue != null) ...[
                Tooltip(
                  message: 'Send after this task finishes (⇧⌘↩)',
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: onQueue,
                    icon: const Icon(Icons.schedule, size: 15),
                    label: const Text('Queue'),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Tooltip(
                message: onQueue == null
                    ? 'Send (⌘↩)'
                    : 'Send now, without waiting (⌘↩)',
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: onSubmit,
                  icon: const Icon(Icons.arrow_upward, size: 15),
                  label: Text(onQueue == null ? 'Send' : 'Send now'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
