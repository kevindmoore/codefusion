import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/conversation/chat_display_items.dart';
import 'package:codefusion/features/conversation/message_bubble.dart';
import 'package:material_ui/material_ui.dart';

/// A finished stretch of tool calls folded into one line. Expanding it shows
/// each call as its own row, as they appeared while the agent worked.
class ToolRunTile extends StatelessWidget {
  const ToolRunTile({super.key, required this.run, this.onOpenFileLink});

  final ToolRunItem run;
  final void Function(String path, int? line)? onOpenFileLink;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        MessageBubble.assistantIndent,
        2,
        0,
        2,
      ),
      child: Material(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            dense: true,
            visualDensity: const VisualDensity(vertical: -4),
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: scheme.onSurfaceVariant,
            collapsedIconColor: scheme.outline,
            leading: Icon(
              Icons.build_circle_outlined,
              size: 13,
              color: scheme.onSurfaceVariant,
            ),
            title: Text(
              run.label,
              style: TextStyle(
                fontFamily: 'monospace',
                fontFamilyFallback: monoFallback,
                fontSize: 11.5,
                color: scheme.onSurfaceVariant,
              ),
            ),
            // While the agent is still working, show the call in progress
            // under the header instead of a row per call.
            subtitle: run.live
                ? Text(
                    run.latestTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontFamilyFallback: monoFallback,
                      fontSize: 11,
                      color: scheme.outline,
                    ),
                  )
                : null,
            children: [
              for (final entry in run.entries)
                MessageBubble(
                  key: ValueKey(entry.id),
                  entry: entry,
                  onOpenFileLink: onOpenFileLink,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
