import 'package:codefusion/features/git/syntax_highlighter.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.entry,
    required this.onOpenFileLink,
  });

  final ChatEntry entry;
  final void Function(String path, int? line) onOpenFileLink;

  static final _fileRefRegex = RegExp(
    r'\b([A-Za-z0-9_./\-]+\.(?:dart|ts|tsx|js|json|yaml|yml|py|md)):(\d+)\b',
  );

  List<({bool isCode, String lang, String content})> _splitSegments(
    String raw,
  ) {
    final segments = <({bool isCode, String lang, String content})>[];
    final fenceRegex = RegExp(r'```([a-zA-Z0-9_-]*)\n([\s\S]*?)```');
    var cursor = 0;
    for (final match in fenceRegex.allMatches(raw)) {
      if (match.start > cursor) {
        segments.add((
          isCode: false,
          lang: '',
          content: raw.substring(cursor, match.start),
        ));
      }
      segments.add((
        isCode: true,
        lang: match.group(1)?.trim() ?? '',
        content: match.group(2) ?? '',
      ));
      cursor = match.end;
    }
    if (cursor < raw.length) {
      segments.add((isCode: false, lang: '', content: raw.substring(cursor)));
    }
    if (segments.isEmpty) {
      segments.add((isCode: false, lang: '', content: raw));
    }
    return segments;
  }

  @override
  Widget build(BuildContext context) {
    final isUser = entry.role == 'user';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final segments = _splitSegments(entry.text);
    final fileMatches = _fileRefRegex.allMatches(entry.text).toList();

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(10),
        constraints: const BoxConstraints(maxWidth: 680),
        decoration: BoxDecoration(
          color: isUser
              ? Theme.of(context).colorScheme.primaryContainer
              : Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final seg in segments)
              if (!seg.isCode)
                SelectableText(
                  seg.content,
                  style: const TextStyle(fontSize: 13),
                )
              else
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            seg.lang.isEmpty ? 'code' : seg.lang,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.grey,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Copy Code',
                            icon: const Icon(Icons.copy, size: 14),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => Clipboard.setData(
                              ClipboardData(text: seg.content),
                            ),
                          ),
                        ],
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SelectableText.rich(
                          CodeSyntaxHighlighter.instance.highlightLine(
                            seg.content.trimRight(),
                            filePath: seg.lang.isEmpty
                                ? 'code.dart'
                                : 'code.${seg.lang}',
                            isDark: isDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            if (fileMatches.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final m in fileMatches.take(5))
                      ActionChip(
                        avatar: const Icon(Icons.open_in_new, size: 12),
                        label: Text(
                          '${m.group(1)}:${m.group(2)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => onOpenFileLink(
                          m.group(1)!,
                          int.tryParse(m.group(2) ?? ''),
                        ),
                      ),
                  ],
                ),
              ),
            if (entry.toolDetails != null)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Execution details',
                  style: TextStyle(fontSize: 11),
                ),
                children: [
                  Text(
                    entry.toolDetails!,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
