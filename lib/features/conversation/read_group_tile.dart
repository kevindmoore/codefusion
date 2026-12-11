import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/conversation/chat_display_items.dart';
import 'package:codefusion/features/conversation/code_block_bubble.dart';
import 'package:codefusion/features/conversation/file_reference.dart';
import 'package:codefusion/features/conversation/message_bubble.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// "Read 5 files": a run of consecutive Read tool calls folded into one line.
/// Expanding it lists each file once; hover a name for its full path.
class ReadGroupTile extends StatelessWidget {
  const ReadGroupTile({super.key, required this.group});

  final ReadGroupItem group;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final files = group.uniquePaths;
    final label = files.length == 1 ? '1 file' : '${files.length} files';
    final style = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
      fontSize: 11.5,
      color: scheme.onSurfaceVariant,
    );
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
            dense: true,
            visualDensity: const VisualDensity(vertical: -4),
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: scheme.onSurfaceVariant,
            collapsedIconColor: scheme.outline,
            leading: Icon(
              Icons.description_outlined,
              size: 13,
              color: scheme.onSurfaceVariant,
            ),
            title: Text('Read $label', style: style),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final path in files)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Tooltip(
                                message: path,
                                child: Text(
                                  FileNames.of(path),
                                  style: style.copyWith(fontSize: 11),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            SelectionContainer.disabled(
                              child: CopyIconButton(
                                text: path,
                                tooltip: FileReference.copyTooltip,
                                dense: true,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
