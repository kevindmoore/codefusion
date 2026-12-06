import 'package:material_ui/material_ui.dart';

/// Shown in place of a conversation when none is selected.
class ConversationEmptyState extends StatelessWidget {
  const ConversationEmptyState({
    super.key,
    required this.hasProject,
    required this.onNewConversation,
  });

  final bool hasProject;
  final VoidCallback onNewConversation;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.forum_outlined, size: 32, color: scheme.outline),
            const SizedBox(height: 12),
            Text(
              hasProject
                  ? 'No conversation selected.'
                  : 'Pick a project first, then start a conversation.',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            if (hasProject) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onNewConversation,
                icon: const Icon(Icons.add_comment_outlined, size: 16),
                label: const Text('New Conversation'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
