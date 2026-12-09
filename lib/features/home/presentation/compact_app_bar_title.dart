import 'package:codefusion/features/home/presentation/brand_title.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// The top bar title on a phone: on the Chat tab, the open chat's name with
/// its project underneath, so it is clear which chat you are in. Elsewhere
/// (or with no chat open) the CodeFusion name.
class CompactAppBarTitle extends StatelessWidget {
  const CompactAppBarTitle({
    super.key,
    required this.store,
    required this.activePanelId,
  });

  final WorkspaceStore store;
  final Signal<String> activePanelId;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final conversation = store.selectedConversation.value;
        if (activePanelId.value != 'conversation' || conversation == null) {
          return const BrandTitle();
        }
        final project = store.selectedProject.value?.name;
        final theme = Theme.of(context);
        return Column(
          key: const Key('compact-chat-title'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              conversation.title.trim().isEmpty
                  ? 'Untitled chat'
                  : conversation.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (project != null)
              Text(
                project,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        );
      },
    );
  }
}
