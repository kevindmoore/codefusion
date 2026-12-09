import 'package:material_ui/material_ui.dart';

/// [message] with every copy of [command] replaced by an ellipsis.
///
/// Tool errors often repeat the whole command they refused to run ("Permission
/// to use Bash with command <script> has been denied"); the card shows the
/// command once on its own, so the repeat is only noise.
String withoutEchoedCommand(String message, String? command) {
  final cmd = command?.trim() ?? '';
  if (cmd.isEmpty || !message.contains(cmd)) return message;
  return message.replaceAll(cmd, '…');
}

/// Selectable text that shows its first [maxLines] lines and lets the reader
/// expand the rest, so a long script cannot fill the screen.
class ClampedSelectableText extends StatefulWidget {
  const ClampedSelectableText({
    super.key,
    required this.text,
    required this.style,
    this.maxLines = 3,
    this.linkStyle,
  });

  final String text;
  final TextStyle style;
  final int maxLines;
  final TextStyle? linkStyle;

  /// Rough characters per line, for text that wraps instead of breaking.
  static const _charsPerLine = 70;

  @override
  State<ClampedSelectableText> createState() => _ClampedSelectableTextState();
}

class _ClampedSelectableTextState extends State<ClampedSelectableText> {
  bool _expanded = false;

  String get _preview {
    final lines = widget.text.split('\n');
    final shown = lines.take(widget.maxLines).join('\n');
    final limit = widget.maxLines * ClampedSelectableText._charsPerLine;
    return shown.length > limit ? shown.substring(0, limit) : shown;
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    final preview = _preview;
    final isLong = preview.length < text.length;
    if (!isLong) return SelectableText(text, style: widget.style);

    final hidden = text.split('\n').length - widget.maxLines;
    final label = _expanded
        ? 'Show less'
        : hidden > 0
        ? 'Show all ($hidden more lines)'
        : 'Show all';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SelectableText(_expanded ? text : '$preview…', style: widget.style),
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              label,
              style: (widget.linkStyle ?? widget.style).copyWith(
                decoration: TextDecoration.underline,
                fontFamily: null,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
