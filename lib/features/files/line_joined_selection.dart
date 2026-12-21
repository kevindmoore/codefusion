import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Makes a copy of a selection that spans several text widgets keep them on
/// separate lines. Flutter joins the selected text of separate widgets with
/// nothing between them, so a copied Markdown preview or chat reply pasted
/// as one line.
///
/// Place it inside a [SelectionArea] and inside any scroll view (a scroll
/// view gathers its children's selections itself), around widgets that each
/// hold a block: heading, paragraph, list item. A list bullet stays on its
/// item's line.
class LineJoinedSelection extends StatefulWidget {
  const LineJoinedSelection({
    super.key,
    required this.child,
    this.breakAfter = false,
  });

  final Widget child;

  /// Ends the copied text with a line break when the selection runs on past
  /// this widget, for one of several items in a list (chat messages), whose
  /// texts the list joins with nothing between them.
  final bool breakAfter;

  @override
  State<LineJoinedSelection> createState() => _LineJoinedSelectionState();
}

class _LineJoinedSelectionState extends State<LineJoinedSelection> {
  late final _delegate = _LineJoiningDelegate(() => widget.breakAfter);

  @override
  void dispose() {
    _delegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SelectionContainer(delegate: _delegate, child: widget.child);
}

class _LineJoiningDelegate extends StaticSelectionContainerDelegate {
  _LineJoiningDelegate(this._breakAfter);

  final bool Function() _breakAfter;

  /// A list item's bullet or number, drawn as its own widget beside the
  /// item's text.
  static final _marker = RegExp(r'^\s*(?:[•◦▪‣-]|\d+[.)])\s*$');

  @override
  SelectedContent? getSelectedContent() {
    final parts = <String>[
      for (final selectable in selectables)
        if (selectable.getSelectedContent() case final SelectedContent data)
          if (data.plainText.isNotEmpty) data.plainText,
    ];
    if (parts.isEmpty) return null;
    final out = StringBuffer();
    var afterMarker = false;
    for (var i = 0; i < parts.length; i++) {
      final part = parts[i];
      if (i > 0) out.write(afterMarker ? ' ' : '\n');
      final marker = _marker.hasMatch(part);
      out.write(marker ? part.trim() : part);
      afterMarker = marker;
    }
    if (_breakAfter() && _runsPastEnd()) out.write('\n');
    return SelectedContent(plainText: out.toString());
  }

  /// Whether the selection reaches the end of this widget's text, so it
  /// carries on into whatever follows.
  bool _runsPastEnd() {
    final range = getSelection();
    if (range == null) return false;
    final end = range.startOffset > range.endOffset
        ? range.startOffset
        : range.endOffset;
    return end >= contentLength;
  }
}
