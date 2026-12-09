import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The composer's keyboard sending: ⌘↩ / Ctrl↩ send, adding Shift queues.
///
/// Paste in Flutter is asynchronous: ⌘V starts reading the clipboard and the
/// text lands a moment later. Dictation and macro keys type ⌘V and then ⌘↩
/// back to back, so the send ran on an empty box and silently did nothing.
/// Sending therefore waits for a paste that is still landing.
class SendShortcuts extends StatefulWidget {
  const SendShortcuts({
    super.key,
    required this.controller,
    required this.onSubmit,
    this.onQueue,
    required this.child,
  });

  /// The field's text; a paste counts as landed when it changes.
  final TextEditingController controller;
  final VoidCallback onSubmit;
  final VoidCallback? onQueue;
  final Widget child;

  @override
  State<SendShortcuts> createState() => _SendShortcutsState();
}

class _SendShortcutsState extends State<SendShortcuts> {
  late final _paste = _TrackedPasteAction(widget.controller);

  @override
  void didUpdateWidget(covariant SendShortcuts oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _paste.controller = widget.controller;
    }
  }

  Future<void> _afterPaste(VoidCallback action) async {
    await _paste.settled;
    if (mounted) action();
  }

  @override
  Widget build(BuildContext context) {
    final onQueue = widget.onQueue;
    return Actions(
      actions: {PasteTextIntent: _paste},
      child: CallbackShortcuts(
        bindings: {
          // Enter alone adds a line; these send. Ctrl works on every
          // platform, and the numpad Enter counts too.
          for (final key in [
            LogicalKeyboardKey.enter,
            LogicalKeyboardKey.numpadEnter,
          ])
            for (final send in [
              SingleActivator(key, meta: true),
              SingleActivator(key, control: true),
            ])
              send: () => _afterPaste(widget.onSubmit),
          if (onQueue != null)
            for (final key in [
              LogicalKeyboardKey.enter,
              LogicalKeyboardKey.numpadEnter,
            ])
              for (final queue in [
                SingleActivator(key, meta: true, shift: true),
                SingleActivator(key, control: true, shift: true),
              ])
                queue: () => _afterPaste(onQueue),
        },
        child: widget.child,
      ),
    );
  }
}

/// Runs the text field's own paste and remembers it until the text lands.
///
/// The field's paste returns nothing to wait on, so the paste counts as
/// landed when the text changes, or after [_limit] if the clipboard held
/// nothing to paste.
class _TrackedPasteAction extends Action<PasteTextIntent> {
  _TrackedPasteAction(this.controller);

  TextEditingController controller;
  static const _limit = Duration(milliseconds: 500);

  Completer<void>? _pending;

  /// Completes once no paste is in flight.
  Future<void> get settled => _pending?.future ?? Future<void>.value();

  @override
  bool isEnabled(PasteTextIntent intent) =>
      callingAction?.isEnabled(intent) ?? false;

  @override
  bool consumesKey(PasteTextIntent intent) =>
      callingAction?.consumesKey(intent) ?? false;

  @override
  Object? invoke(PasteTextIntent intent) {
    final before = controller.text;
    final done = Completer<void>();
    _pending = done;
    late final Timer timer;
    late final VoidCallback onChange;
    void finish() {
      controller.removeListener(onChange);
      timer.cancel();
      if (!done.isCompleted) done.complete();
      if (identical(_pending, done)) _pending = null;
    }

    onChange = () {
      if (controller.text != before) finish();
    };
    timer = Timer(_limit, finish);
    controller.addListener(onChange);
    return callingAction?.invoke(intent);
  }
}
