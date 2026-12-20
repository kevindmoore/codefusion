import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Makes a copy of a selection that spans several line widgets keep its line
/// breaks. Flutter joins the selected text of separate widgets with nothing
/// between them, so a copied file pasted as one long line.
///
/// Place it inside a [SelectionArea], around widgets that each hold one line.
class LineJoinedSelection extends StatefulWidget {
  const LineJoinedSelection({super.key, required this.child});

  final Widget child;

  @override
  State<LineJoinedSelection> createState() => _LineJoinedSelectionState();
}

class _LineJoinedSelectionState extends State<LineJoinedSelection> {
  final _delegate = _LineJoiningDelegate();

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
  @override
  SelectedContent? getSelectedContent() {
    final lines = <String>[
      for (final selectable in selectables)
        if (selectable.getSelectedContent() case final SelectedContent data)
          data.plainText,
    ];
    if (lines.isEmpty) return null;
    return SelectedContent(plainText: lines.join('\n'));
  }
}
