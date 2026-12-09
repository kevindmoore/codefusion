import 'package:codefusion/features/conversation/provider_usage_dialog.dart';
import 'package:codefusion/features/conversation/usage_chip.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// The [UsageChip] for one conversation, kept current as usage events
/// arrive. Shown for the providers that report usage: Claude Code (context
/// and subscription limits), Codex (context) and the ACP agents such as
/// Gemini (context, when they send it). Clicking it opens the usage pop-up
/// for every provider; before any usage is known it is just an icon.
class ConversationUsageChip extends StatelessWidget {
  const ConversationUsageChip({
    super.key,
    required this.store,
    required this.conversation,
  });

  final WorkspaceStore store;
  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final provider = conversation.provider;
        final usage = provider == ProviderKind.lmStudio
            ? null
            : store.usage.forConversation(
                conversation.id,
                withLimits: provider == ProviderKind.claudeCode,
              );
        void open() => showProviderUsageDialog(context, store);
        final known = usage != null && !usage.isEmpty;
        final muted = Theme.of(context).colorScheme.onSurfaceVariant;
        // The circle alone didn't say what it was; the caption does.
        return InkWell(
          key: const ValueKey('usage-limits-button'),
          borderRadius: BorderRadius.circular(12),
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (known)
                  UsageChip(usage: usage)
                else
                  Tooltip(
                    message: 'AI usage limits',
                    child: Icon(Icons.data_usage, size: 16, color: muted),
                  ),
                const SizedBox(height: 2),
                // About as wide as the old icon button, so the header on a
                // phone doesn't spill onto another line; it shrinks a bit
                // rather than grow wider.
                SizedBox(
                  width: known ? null : 40,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'AI limits',
                      style: TextStyle(fontSize: 9.5, color: muted),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
