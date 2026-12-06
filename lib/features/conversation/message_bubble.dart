import 'package:codefusion/features/conversation/formatted_message_text.dart';
import 'package:codefusion/features/conversation/permission_summary.dart';
import 'package:codefusion/features/git/syntax_highlighter.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.entry,
    required this.onOpenFileLink,
    this.onRunCommand,
  });

  final ChatEntry entry;
  final void Function(String path, int? line) onOpenFileLink;

  /// Types a shell command into the project's Terminal (without pressing
  /// Enter). Null hides the Run button.
  final void Function(String command)? onRunCommand;

  static const _shellLangs = {'', 'bash', 'sh', 'shell', 'zsh', 'console'};

  /// Left offset of assistant text (avatar + gap); tool rows, cards and the
  /// thinking indicator align to it.
  static const assistantIndent = 36.0;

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
    final scheme = Theme.of(context).colorScheme;
    if (entry.role == 'routing') {
      // Auto mode's pick, shown before the provider starts the turn.
      return Padding(
        padding: const EdgeInsets.fromLTRB(assistantIndent, 4, 0, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.alt_route, size: 14, color: scheme.primary),
            const SizedBox(width: 6),
            Expanded(
              child: SelectableText(
                entry.text,
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (entry.role == 'tool') {
      final summary = PermissionSummary.summarizeTool(
        entry.text,
        entry.toolDetails,
      );
      return Padding(
        padding: const EdgeInsets.fromLTRB(assistantIndent, 2, 0, 2),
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
                Icons.terminal,
                size: 13,
                color: scheme.onSurfaceVariant,
              ),
              title: Text(
                summary.title,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              children: [
                if (summary.detail.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SelectableText(
                        summary.detail,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    final segments = _splitSegments(entry.text);
    final fileMatches = _fileRefRegex.allMatches(entry.text).toList();

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final seg in segments)
          if (!seg.isCode)
            FormattedMessageText(text: seg.content)
          else
            Container(
              margin: const EdgeInsets.symmetric(vertical: 6),
              padding: const EdgeInsets.fromLTRB(10, 2, 2, 10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        seg.lang.isEmpty ? 'code' : seg.lang,
                        style: TextStyle(
                          fontSize: 10,
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                      const Spacer(),
                      if (onRunCommand != null &&
                          _shellLangs.contains(seg.lang.toLowerCase()))
                        IconButton(
                          tooltip: 'Run in Terminal',
                          icon: const Icon(Icons.play_arrow, size: 16),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => onRunCommand!(seg.content),
                        ),
                      IconButton(
                        tooltip: 'Copy Code',
                        icon: const Icon(Icons.copy, size: 14),
                        visualDensity: VisualDensity.compact,
                        onPressed: () =>
                            Clipboard.setData(ClipboardData(text: seg.content)),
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
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(
              'Execution details',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
            children: [
              Text(
                entry.toolDetails!,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              ),
            ],
          ),
      ],
    );

    if (isUser) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 12, bottom: 8),
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 10,
                  backgroundColor: scheme.primary.withValues(alpha: 0.16),
                  child: Icon(Icons.person, size: 13, color: scheme.primary),
                ),
                const SizedBox(width: 8),
                Text(
                  'You',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            body,
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _AssistantAvatar(),
          const SizedBox(width: assistantIndent - _AssistantAvatar.size),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                body,
                if (entry.text.trim().isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      tooltip: 'Copy reply',
                      icon: Icon(
                        Icons.copy_outlined,
                        size: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.all(2),
                      constraints: const BoxConstraints(
                        minWidth: 24,
                        minHeight: 24,
                      ),
                      onPressed: () =>
                          Clipboard.setData(ClipboardData(text: entry.text)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AssistantAvatar extends StatelessWidget {
  const _AssistantAvatar();

  static const size = 24.0;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      margin: const EdgeInsets.only(top: 1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primary, const Color(0xFFA78BFA)],
        ),
      ),
      child: const Icon(Icons.auto_awesome, size: 13, color: Colors.white),
    );
  }
}
