import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/git/syntax_highlighter.dart';
import 'package:material_ui/material_ui.dart';

/// A file's source as one selectable text with line numbers beside it.
///
/// One text, not a widget per line: a copy keeps the line breaks and
/// Select All takes the whole file. Lines don't wrap, so the numbers stay
/// level with their lines; long lines scroll sideways.
class SourceTextView extends StatefulWidget {
  const SourceTextView({
    super.key,
    required this.filePath,
    required this.lines,
    this.line,
    this.jump = 0,
  });

  final String filePath;
  final List<String> lines;

  /// A line (from 1) to scroll to and mark. A new [jump] scrolls again.
  final int? line;
  final int jump;

  static const _fontSize = 12.0;
  static const _lineHeight = 1.5;

  /// Both columns use this, so line N of the numbers sits beside line N.
  static const _strut = StrutStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: monoFallback,
    fontSize: _fontSize,
    height: _lineHeight,
    forceStrutHeight: true,
  );

  @override
  State<SourceTextView> createState() => _SourceTextViewState();
}

class _SourceTextViewState extends State<SourceTextView> {
  static const _padding = 8.0;

  final _scroll = ScrollController();

  /// Null when there is no such line (the file may have got shorter).
  int? get _line {
    final line = widget.line;
    return line != null && line >= 1 && line <= widget.lines.length
        ? line
        : null;
  }

  double get _rowHeight =>
      MediaQuery.textScalerOf(context).scale(SourceTextView._fontSize) *
      SourceTextView._lineHeight;

  @override
  void initState() {
    super.initState();
    _scrollToLine();
  }

  @override
  void didUpdateWidget(SourceTextView old) {
    super.didUpdateWidget(old);
    if (old.jump != widget.jump) _scrollToLine();
  }

  void _scrollToLine() {
    if (_line == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final line = _line;
      if (!mounted || line == null || !_scroll.hasClients) return;
      final at = _scroll.position;
      final top = _padding + (line - 1) * _rowHeight;
      _scroll.jumpTo(
        (top - at.viewportDimension / 3).clamp(0, at.maxScrollExtent),
      );
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.lines;
    final line = _line;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final numbers = List.generate(lines.length, (i) => '${i + 1}').join('\n');
    return SelectionArea(
      child: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.all(_padding),
        child: Stack(
          children: [
            if (line != null)
              Positioned(
                key: const ValueKey('linked-line'),
                top: (line - 1) * _rowHeight,
                left: 0,
                right: 0,
                height: _rowHeight,
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.primary
                      .withValues(alpha: 0.18),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectionContainer.disabled(
                  child: SizedBox(
                    width: 44,
                    child: Text(
                      numbers,
                      textAlign: TextAlign.right,
                      strutStyle: SourceTextView._strut,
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
                        filePath: widget.filePath,
                        isDark: isDark,
                        fontSize: SourceTextView._fontSize,
                      ),
                      strutStyle: SourceTextView._strut,
                      softWrap: false,
                    ),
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
