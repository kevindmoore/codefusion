import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/git/syntax_highlighter.dart';
import 'package:material_ui/material_ui.dart';

/// A file's source as one selectable text with line numbers beside it.
///
/// One text, not a widget per line: a copy keeps the line breaks and
/// Select All takes the whole file. Lines don't wrap, so the numbers stay
/// level with their lines; long lines scroll sideways.
class SourceTextView extends StatelessWidget {
  const SourceTextView({
    super.key,
    required this.filePath,
    required this.lines,
  });

  final String filePath;
  final List<String> lines;

  static const _fontSize = 12.0;

  /// Both columns use this, so line N of the numbers sits beside line N.
  static const _strut = StrutStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: monoFallback,
    fontSize: _fontSize,
    height: 1.5,
    forceStrutHeight: true,
  );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final numbers = List.generate(lines.length, (i) => '${i + 1}').join('\n');
    return SelectionArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectionContainer.disabled(
              child: SizedBox(
                width: 44,
                child: Text(
                  numbers,
                  textAlign: TextAlign.right,
                  strutStyle: _strut,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontFamilyFallback: monoFallback,
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text.rich(
                  CodeSyntaxHighlighter.instance.highlight(
                    lines.join('\n'),
                    filePath: filePath,
                    isDark: isDark,
                    fontSize: _fontSize,
                  ),
                  strutStyle: _strut,
                  softWrap: false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
