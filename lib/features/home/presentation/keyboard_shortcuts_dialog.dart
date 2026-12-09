import 'package:material_ui/material_ui.dart';

/// Displays a categorized keyboard shortcuts reference aligned with common
/// desktop AI coding apps (Antigravity, Claude Code, and Codex).
Future<void> showKeyboardShortcutsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _KeyboardShortcutsDialog(),
  );
}

class _ShortcutItem {
  const _ShortcutItem(this.keys, this.description);

  final List<String> keys;
  final String description;
}

class _ShortcutSection {
  const _ShortcutSection(this.title, this.items);

  final String title;
  final List<_ShortcutItem> items;
}

const _sections = <_ShortcutSection>[
  _ShortcutSection('AI Composer', [
    _ShortcutItem(['⌘', '↩'], 'Send message to AI'),
    _ShortcutItem(['⇧', '⌘', '↩'], 'Queue message until the task finishes'),
    _ShortcutItem(['↩'], 'Insert new line'),
  ]),
  _ShortcutSection('Workspace & Navigation', [
    _ShortcutItem(['⌘', ','], 'Open Settings'),
    _ShortcutItem(['⌃', '`'], 'Show Terminal'),
    _ShortcutItem(['⌘', 'K'], 'Open Command Palette'),
    _ShortcutItem(['⌘', '/'], 'Show Keyboard Shortcuts'),
    _ShortcutItem(['⌘', 'N'], 'New Conversation'),
    _ShortcutItem(['⌘', 'O'], 'Add / Open Project'),
  ]),
  _ShortcutSection('Code Review & Panels', [
    _ShortcutItem(['⌘', 'R'], 'Review Changes (Changed Files + Diff)'),
    _ShortcutItem(['⌘', '1'], 'Focus Projects'),
    _ShortcutItem(['⌘', '2'], 'Focus AI Conversation'),
    _ShortcutItem(['⌘', '3'], 'Focus Changed Files'),
    _ShortcutItem(['⌘', '4'], 'Focus Diff Viewer'),
  ]),
];

class _KeyboardShortcutsDialog extends StatelessWidget {
  const _KeyboardShortcutsDialog();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.keyboard_outlined, size: 20),
          SizedBox(width: 8),
          Text('Keyboard Shortcuts'),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Standard shortcuts shared across Antigravity, Claude Code, and Codex.',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              for (final section in _sections) ...[
                Text(
                  section.title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 6),
                for (final item in section.items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.description,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < item.keys.length; i++) ...[
                              if (i > 0) const SizedBox(width: 4),
                              _KeyCap(label: item.keys[i]),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _KeyCap extends StatelessWidget {
  const _KeyCap({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 26),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: scheme.outlineVariant),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          fontFamily: 'monospace',
        ),
      ),
    );
  }
}
