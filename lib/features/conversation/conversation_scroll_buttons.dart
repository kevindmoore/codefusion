import 'package:material_ui/material_ui.dart';

/// Compact floating top/bottom scroll controls overlaid near the bottom-right
/// of the conversation transcript when it is scrollable.
class ConversationScrollButtons extends StatefulWidget {
  const ConversationScrollButtons({
    super.key,
    required this.controller,
    this.reversed = false,
  });

  final ScrollController controller;

  /// True when the list is `reverse: true`, so offset 0 is the bottom.
  final bool reversed;

  @override
  State<ConversationScrollButtons> createState() =>
      _ConversationScrollButtonsState();
}

class _ConversationScrollButtonsState extends State<ConversationScrollButtons> {
  static const _edgeThreshold = 4.0;
  static const _animDuration = Duration(milliseconds: 220);

  bool _canScroll = false;
  bool _atTop = true;
  bool _atBottom = true;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncMetrics);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncMetrics());
  }

  @override
  void didUpdateWidget(covariant ConversationScrollButtons oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncMetrics);
      widget.controller.addListener(_syncMetrics);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncMetrics());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncMetrics);
    super.dispose();
  }

  void _syncMetrics() {
    if (!mounted) return;
    if (!widget.controller.hasClients) {
      if (_canScroll) setState(() => _canScroll = false);
      return;
    }
    final pos = widget.controller.position;
    final max = pos.maxScrollExtent;
    final nextCanScroll = max > _edgeThreshold;
    final atStart = pos.pixels <= _edgeThreshold;
    final atEnd = pos.pixels >= max - _edgeThreshold;
    final nextAtTop = widget.reversed ? atEnd : atStart;
    final nextAtBottom = widget.reversed ? atStart : atEnd;
    if (nextCanScroll != _canScroll ||
        nextAtTop != _atTop ||
        nextAtBottom != _atBottom) {
      setState(() {
        _canScroll = nextCanScroll;
        _atTop = nextAtTop;
        _atBottom = nextAtBottom;
      });
    }
  }

  double get _topOffset =>
      widget.reversed ? widget.controller.position.maxScrollExtent : 0;

  double get _bottomOffset =>
      widget.reversed ? 0 : widget.controller.position.maxScrollExtent;

  void _scrollTo(double target) {
    if (!widget.controller.hasClients) return;
    widget.controller.animateTo(
      target,
      duration: _animDuration,
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_canScroll) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh.withValues(alpha: 0.92),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Scroll to top',
            icon: const Icon(Icons.vertical_align_top, size: 15),
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: _atTop ? null : () => _scrollTo(_topOffset),
          ),
          Container(width: 1, height: 14, color: scheme.outlineVariant),
          IconButton(
            tooltip: 'Scroll to bottom',
            icon: const Icon(Icons.vertical_align_bottom, size: 15),
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: _atBottom ? null : () => _scrollTo(_bottomOffset),
          ),
        ],
      ),
    );
  }
}
