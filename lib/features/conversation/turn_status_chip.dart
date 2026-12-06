import 'package:codefusion/app/app_theme.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The small status pill in the conversation header (Thinking, Done...).
class TurnStatusChip extends StatelessWidget {
  const TurnStatusChip({super.key, required this.status});

  final ConversationStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cf = context.cfColors;
    final (label, color, icon) = switch (status) {
      ConversationStatus.working => ('Thinking...', scheme.primary, null),
      ConversationStatus.completed => (
        'Done',
        cf.added,
        Icons.check_circle_outline,
      ),
      ConversationStatus.failed => (
        'Failed',
        scheme.error,
        Icons.error_outline,
      ),
      ConversationStatus.waitingForPermission => (
        'Needs Approval',
        scheme.tertiary,
        Icons.gpp_maybe_outlined,
      ),
      ConversationStatus.waitingForInput => (
        'Waiting for Input',
        scheme.secondary,
        Icons.hourglass_empty,
      ),
      ConversationStatus.reviewReady => (
        'Review Ready',
        cf.added,
        Icons.rate_review_outlined,
      ),
      ConversationStatus.idle => ('', scheme.outline, null),
    };
    if (label.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status == ConversationStatus.working)
            SizedBox(
              width: 11,
              height: 11,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          else if (icon != null)
            Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
