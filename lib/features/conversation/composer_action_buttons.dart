import 'package:codefusion/app/app_shortcuts.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:material_ui/material_ui.dart';

/// Attach, Stop, Queue and Send at the end of the composer bar.
///
/// With [iconOnly] (a narrow phone while a turn runs) Stop, Queue and
/// Send now drop their labels, so the model pickers keep room; the
/// tooltips still say what each does.
class ComposerActionButtons extends StatelessWidget {
  const ComposerActionButtons({
    super.key,
    required this.onAttach,
    required this.onStop,
    required this.onQueue,
    required this.onSubmit,
    this.iconOnly = false,
  });

  /// `null` while an attachment uploads; the button shows a spinner.
  final VoidCallback? onAttach;
  final VoidCallback? onStop;
  final VoidCallback? onQueue;
  final VoidCallback onSubmit;
  final bool iconOnly;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mobile = PlatformInfo.isMobile;
    final running = onStop != null || onQueue != null;
    final compactIcons = iconOnly && running;
    final gap = SizedBox(width: compactIcons ? 2 : 6);
    final sendTip = onQueue == null
        ? (mobile ? 'Send' : 'Send (${AppShortcuts.hint('↩')})')
        : (mobile
              ? 'Stop the current turn and send this now'
              : 'Stop the current turn and send this now '
                    '(${AppShortcuts.hint('↩')})');
    final queueTip = mobile
        ? 'Send after this task finishes'
        : 'Send after this task finishes '
              '(${AppShortcuts.hint('↩', shift: true)})';
    final stopStyle = OutlinedButton.styleFrom(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      foregroundColor: scheme.error,
      side: BorderSide(color: scheme.error.withValues(alpha: 0.6)),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: onAttach == null ? 'Uploading…' : 'Attach Files',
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
        SizedBox(width: compactIcons ? 0 : 4),
        if (onStop != null) ...[
          compactIcons
              ? IconButton.outlined(
                  key: const ValueKey('composer-stop'),
                  tooltip: 'Stop the agent now',
                  visualDensity: VisualDensity.compact,
                  color: scheme.error,
                  style: IconButton.styleFrom(
                    side: BorderSide(
                      color: scheme.error.withValues(alpha: 0.6),
                    ),
                  ),
                  onPressed: onStop,
                  icon: const Icon(Icons.stop_rounded, size: 18),
                )
              : Tooltip(
                  message: 'Stop the agent now',
                  child: OutlinedButton.icon(
                    key: const ValueKey('composer-stop'),
                    style: stopStyle,
                    onPressed: onStop,
                    icon: const Icon(Icons.stop_rounded, size: 16),
                    label: const Text('Stop'),
                  ),
                ),
          gap,
        ],
        if (onQueue != null) ...[
          compactIcons
              ? IconButton.outlined(
                  key: const ValueKey('composer-queue'),
                  tooltip: queueTip,
                  visualDensity: VisualDensity.compact,
                  onPressed: onQueue,
                  icon: const Icon(Icons.schedule, size: 17),
                )
              : Tooltip(
                  message: queueTip,
                  child: OutlinedButton.icon(
                    key: const ValueKey('composer-queue'),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: onQueue,
                    icon: const Icon(Icons.schedule, size: 15),
                    label: const Text('Queue'),
                  ),
                ),
          gap,
        ],
        if (compactIcons)
          IconButton.filled(
            key: const ValueKey('composer-send'),
            tooltip: sendTip,
            visualDensity: VisualDensity.compact,
            onPressed: onSubmit,
            icon: const Icon(Icons.arrow_upward, size: 17),
          )
        else
          Tooltip(
            message: sendTip,
            child: FilledButton.icon(
              key: const ValueKey('composer-send'),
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
    );
  }
}
