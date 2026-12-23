import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/git/syntax_highlighter.dart';
import 'package:codefusion/features/home/state/review_comment.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// One line of a diff, inline or side by side, with the review comments on
/// it underneath. Hovering shows a comment button; touch screens comment by
/// tapping the line.
class DiffLineRow extends StatelessWidget {
  const DiffLineRow({
    super.key,
    required this.filePath,
    required this.line,
    required this.comments,
    required this.sideBySide,
    required this.onComment,
    required this.onDeleteComment,
  });

  final String filePath;
  final DiffLine line;

  /// The comments on this line only.
  final List<ReviewComment> comments;
  final bool sideBySide;

  /// Adds a comment, or edits [existing].
  final void Function({ReviewComment? existing}) onComment;
  final void Function(ReviewComment comment) onDeleteComment;

  static const _mono = TextStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: monoFallback,
    fontSize: 12,
  );

  /// The width of the comment button slot before each line.
  static const _slotWidth = 22.0;

  bool get _canComment =>
      (line.kind == DiffLineKind.delete
          ? line.oldLineNumber
          : line.newLineNumber) !=
      null;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Hover(
        builder: (hovered) => InkWell(
          onTap: _canComment ? () => onComment() : null,
          child: sideBySide
              ? _sideBySideRow(context, hovered)
              : _inlineRow(context, hovered),
        ),
      ),
      for (final c in comments)
        _bubble(context, c, indent: sideBySide ? _slotWidth : _slotWidth + 72),
    ],
  );

  Widget _slot(BuildContext context, bool hovered) => SizedBox(
    width: _slotWidth,
    height: 18,
    child: hovered && _canComment
        ? IconButton(
            tooltip: 'Comment on this line',
            padding: EdgeInsets.zero,
            iconSize: 14,
            constraints: const BoxConstraints(),
            color: Theme.of(context).colorScheme.primary,
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: () => onComment(),
          )
        : null,
  );

  Widget _inlineRow(BuildContext context, bool hovered) {
    final gutterStyle = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
      fontSize: 11,
      color: Theme.of(context).colorScheme.outline,
    );
    return Container(
      color: switch (line.kind) {
        DiffLineKind.add => context.cfColors.addedTint,
        DiffLineKind.delete => context.cfColors.removedTint,
        DiffLineKind.context => Colors.transparent,
      },
      padding: const EdgeInsets.only(right: 8, top: 1, bottom: 1),
      child: Row(
        children: [
          _slot(context, hovered),
          SizedBox(
            width: 36,
            child: Text(
              line.oldLineNumber?.toString() ?? '',
              style: gutterStyle,
            ),
          ),
          SizedBox(
            width: 36,
            child: Text(
              line.newLineNumber?.toString() ?? '',
              style: gutterStyle,
            ),
          ),
          Text(switch (line.kind) {
            DiffLineKind.add => '+',
            DiffLineKind.delete => '-',
            DiffLineKind.context => ' ',
          }, style: _mono),
          const SizedBox(width: 6),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SelectableText.rich(
                CodeSyntaxHighlighter.instance.highlightLine(
                  line.content,
                  filePath: filePath,
                  isDark: Theme.of(context).brightness == Brightness.dark,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sideBySideRow(BuildContext context, bool hovered) {
    final isDel = line.kind == DiffLineKind.delete;
    final isAdd = line.kind == DiffLineKind.add;
    Widget side(Color tint, String text) => Expanded(
      child: Container(
        color: tint,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        child: Text(text, style: _mono, overflow: TextOverflow.ellipsis),
      ),
    );
    return Row(
      children: [
        _slot(context, hovered),
        side(
          isDel ? context.cfColors.removedTint : Colors.transparent,
          isAdd ? '' : '${line.oldLineNumber ?? ''}  ${line.content}',
        ),
        const VerticalDivider(width: 1),
        side(
          isAdd ? context.cfColors.addedTint : Colors.transparent,
          isDel ? '' : '${line.newLineNumber ?? ''}  ${line.content}',
        ),
      ],
    );
  }

  Widget _bubble(
    BuildContext context,
    ReviewComment c, {
    required double indent,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: EdgeInsets.only(left: indent, right: 12, top: 2, bottom: 2),
      padding: const EdgeInsets.only(left: 8, top: 4, bottom: 4, right: 2),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, right: 6),
            child: Icon(
              Icons.chat_bubble_outline,
              size: 12,
              color: scheme.onSecondaryContainer,
            ),
          ),
          Expanded(
            child: SelectableText(
              '${c.lineLabel}: ${c.text}',
              style: TextStyle(
                fontSize: 11,
                color: scheme.onSecondaryContainer,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Edit Comment',
            iconSize: 14,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => onComment(existing: c),
          ),
          IconButton(
            tooltip: 'Delete Comment',
            iconSize: 14,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline),
            onPressed: () => onDeleteComment(c),
          ),
        ],
      ),
    );
  }
}

/// Rebuilds [builder] with whether the pointer is over it.
class _Hover extends StatefulWidget {
  const _Hover({required this.builder});

  final Widget Function(bool hovered) builder;

  @override
  State<_Hover> createState() => _HoverState();
}

class _HoverState extends State<_Hover> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: widget.builder(_hovered),
  );
}
