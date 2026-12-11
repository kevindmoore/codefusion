import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/conversation/code_block_bubble.dart';
import 'package:codefusion/features/conversation/file_reference.dart';
import 'package:material_ui/material_ui.dart';

import 'paragraph_breaker.dart';

/// Renders message prose with lightweight Markdown formatting (headings,
/// bullet/numbered lists, **bold**, *italic*, and `inline code`).
///
/// The text is plain [Text]: the conversation wraps all its messages in one
/// [SelectionArea], so a drag can run across paragraphs, list items, code
/// and messages. A [SelectableText] per paragraph would stop it at the
/// paragraph's edge.
class FormattedMessageText extends StatelessWidget {
  const FormattedMessageText({super.key, required this.text});

  final String text;

  static final _headingRegex = RegExp(r'^(#{1,3})\s+(.+)$');
  static final _bulletRegex = RegExp(r'^(\s*)[-*]\s+(.+)$');
  static final _orderedRegex = RegExp(r'^(\s*)(\d+)\.\s+(.+)$');
  static final _inlineRegex = RegExp(
    r'(`[^`\n]+`|\*\*[^*\n]+\*\*|\*[^*\n]+\*)',
  );

  @override
  Widget build(BuildContext context) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final baseStyle = TextStyle(
      fontSize: 13.5,
      height: 1.6,
      color: scheme.onSurface,
    );
    final codeBg = scheme.surfaceContainerLowest;
    final codeColor = scheme.primary;

    final lines = trimmed.split('\n');
    final blocks = <Widget>[];
    final paragraphLines = <String>[];

    void flushParagraph() {
      if (paragraphLines.isEmpty) return;
      final joined = paragraphLines.map(breakLongParagraph).join('\n');
      paragraphLines.clear();
      for (final part in joined.split('\n\n')) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text.rich(
              TextSpan(
                style: baseStyle,
                children: _parseInline(part, baseStyle, codeBg, codeColor),
              ),
            ),
          ),
        );
      }
    }

    for (final line in lines) {
      if (line.trim().isEmpty) {
        flushParagraph();
        continue;
      }

      final heading = _headingRegex.firstMatch(line);
      if (heading != null) {
        flushParagraph();
        final level = heading.group(1)!.length;
        final headingStyle = baseStyle.copyWith(
          fontSize: level == 1 ? 16 : (level == 2 ? 14.5 : 13.5),
          fontWeight: FontWeight.w700,
          height: 1.35,
        );
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Text.rich(
              TextSpan(
                style: headingStyle,
                children: _parseInline(
                  heading.group(2)!,
                  headingStyle,
                  codeBg,
                  codeColor,
                ),
              ),
            ),
          ),
        );
        continue;
      }

      final bullet = _bulletRegex.firstMatch(line);
      if (bullet != null) {
        flushParagraph();
        final indent = (bullet.group(1)!.length ~/ 2) * 14.0;
        blocks.add(
          Padding(
            padding: EdgeInsets.only(left: 4 + indent, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '•  ',
                  style: baseStyle.copyWith(color: scheme.onSurfaceVariant),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: baseStyle,
                      children: _parseInline(
                        bullet.group(2)!,
                        baseStyle,
                        codeBg,
                        codeColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      final ordered = _orderedRegex.firstMatch(line);
      if (ordered != null) {
        flushParagraph();
        final indent = (ordered.group(1)!.length ~/ 2) * 14.0;
        blocks.add(
          Padding(
            padding: EdgeInsets.only(left: 4 + indent, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${ordered.group(2)}. ',
                  style: baseStyle.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: baseStyle,
                      children: _parseInline(
                        ordered.group(3)!,
                        baseStyle,
                        codeBg,
                        codeColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        continue;
      }

      paragraphLines.add(line);
    }
    flushParagraph();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: blocks,
    );
  }

  List<InlineSpan> _parseInline(
    String input,
    TextStyle base,
    Color codeBg,
    Color codeColor,
  ) {
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in _inlineRegex.allMatches(input)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: input.substring(cursor, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('`') && token.endsWith('`')) {
        final code = token.substring(1, token.length - 1);
        spans.add(
          TextSpan(
            text: code,
            style: base.copyWith(
              fontFamily: 'monospace',
              fontFamilyFallback: monoFallback,
              fontSize: (base.fontSize ?? 13.5) - 1,
              backgroundColor: codeBg,
              color: codeColor,
            ),
          ),
        );
        // A file name in code style gets a copy button right after it.
        final file = FileReference.tryParse(code);
        if (file != null) {
          spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: SelectionContainer.disabled(
                child: Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: CopyIconButton(
                    text: file.path,
                    tooltip: FileReference.copyTooltip,
                    dense: true,
                  ),
                ),
              ),
            ),
          );
        }
      } else if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: base.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (token.startsWith('*') && token.endsWith('*')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: base.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      }
      cursor = match.end;
    }
    if (cursor < input.length) {
      spans.add(TextSpan(text: input.substring(cursor)));
    }
    return spans;
  }
}
