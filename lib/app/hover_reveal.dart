import 'package:material_ui/material_ui.dart';

/// Wraps a row and passes whether the pointer is over it, so secondary
/// actions can stay quiet until the row is hovered (or [alwaysShow] is
/// true, e.g. for the selected row). Quiet actions are dimmed, not removed:
/// they keep their space and stay clickable, so touch input (which has no
/// hover) still works.
class HoverReveal extends StatefulWidget {
  const HoverReveal({
    required this.builder,
    this.alwaysShow = false,
    super.key,
  });

  final Widget Function(BuildContext context, bool revealed) builder;
  final bool alwaysShow;

  /// A list row inset from the panel edges so its rounded selection pill
  /// floats inside the panel, with hover tracking for its actions.
  static Widget row({
    required bool selected,
    required Widget Function(BuildContext context, bool revealed) builder,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      child: HoverReveal(alwaysShow: selected, builder: builder),
    );
  }

  /// Full strength when [revealed], dimmed otherwise.
  static Widget actions({required bool revealed, required Widget child}) {
    return AnimatedOpacity(
      opacity: revealed ? 1 : 0.3,
      duration: const Duration(milliseconds: 120),
      child: child,
    );
  }

  @override
  State<HoverReveal> createState() => _HoverRevealState();
}

class _HoverRevealState extends State<HoverReveal> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    // Touch-only devices have no hover, so never dim actions there.
    final hasMouse = WidgetsBinding.instance.mouseTracker.mouseIsConnected;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: widget.builder(
        context,
        _hovered || widget.alwaysShow || !hasMouse,
      ),
    );
  }
}
