import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/app_theme.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for a review comment's text, quoting the diff line it's on. It owns
/// its text controller so the controller outlives the closing animation.
class ReviewCommentDialog extends StatefulWidget {
  const ReviewCommentDialog({
    super.key,
    required this.title,
    required this.line,
    this.initialText = '',
  });

  final String title;
  final DiffLine line;
  final String initialText;

  /// Shows the dialog; returns the trimmed text, or null when cancelled.
  static Future<String?> show(
    BuildContext context, {
    required String title,
    required DiffLine line,
    String initialText = '',
  }) => showDialog<String>(
    context: context,
    builder: (_) =>
        ReviewCommentDialog(title: title, line: line, initialText: initialText),
  );

  @override
  State<ReviewCommentDialog> createState() => _ReviewCommentDialogState();
}

class _ReviewCommentDialogState extends State<ReviewCommentDialog> {
  late final _controller = TextEditingController(text: widget.initialText);

  /// The dialog's content width; narrower screens shrink it.
  static const width = 480.0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.line.content.trim();
    // AlertDialog sizes itself to its widest child, and a text field or a
    // Text is as wide as its longest line. A fixed width stops a long comment,
    // code line or file name stretching the dialog; a narrow screen still
    // shrinks it.
    return AlertDialog(
      scrollable: true,
      title: SizedBox(
        width: width,
        child: Text(widget.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
      content: SizedBox(width: width, child: _content(code)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }

  Widget _content(String code) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (code.isNotEmpty) ...[
        Container(
          padding: const EdgeInsets.all(8),
          color: switch (widget.line.kind) {
            DiffLineKind.delete => context.cfColors.removedTint,
            DiffLineKind.add => context.cfColors.addedTint,
            DiffLineKind.context => Theme.of(
              context,
            ).colorScheme.surfaceContainerLowest,
          },
          child: Text(
            code,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontFamilyFallback: monoFallback,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
      TextField(
        key: const ValueKey('review-comment-field'),
        controller: _controller,
        autofocus: true,
        minLines: 2,
        maxLines: 6,
        decoration: const InputDecoration(
          hintText: 'Ask a question or request a change...',
          border: OutlineInputBorder(),
        ),
      ),
    ],
  );
}
