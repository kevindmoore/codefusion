import 'package:flutter/widgets.dart';

/// Rebuilds [builder] with the on-screen keyboard's height, read from the
/// window itself.
///
/// `MediaQuery.viewInsets` cannot be used under a Scaffold: the Scaffold
/// shrinks its body for the keyboard and then reports a keyboard height of 0
/// to it, so code below it never learns the keyboard is open.
class KeyboardHeight extends StatefulWidget {
  const KeyboardHeight({required this.builder, super.key});

  final Widget Function(BuildContext context, double height) builder;

  @override
  State<KeyboardHeight> createState() => _KeyboardHeightState();
}

class _KeyboardHeightState extends State<KeyboardHeight>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final view = View.of(context);
    return widget.builder(
      context,
      view.viewInsets.bottom / view.devicePixelRatio,
    );
  }
}
