import 'package:codefusion/features/conversation/composer_action_buttons.dart';
import 'package:codefusion/features/conversation/send_shortcuts.dart';
import 'package:codefusion/features/conversation/slash_command_menu.dart';
import 'package:codefusion/features/conversation/speech_input_button.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The raised input box at the bottom of a conversation: attachments on
/// top, the text field, then a bar with the model pickers and actions.
///
/// The text box keeps keyboard focus: clicking Send, Queue or Attach does
/// not move it to the button, so typing carries on and ⌘↩ keeps working.
class ConversationComposer extends StatefulWidget {
  const ConversationComposer({
    super.key,
    required this.controller,
    required this.attachedPaths,
    required this.pickers,
    required this.onAttach,
    required this.onRemoveAttachment,
    required this.onSubmit,
    this.onQueue,
    this.queued = const [],
    this.onRemoveQueued,
    this.onStop,
    this.compact = false,
    this.speechEngine,
    this.loadCommands,
    this.commandsKey = '',
  });

  /// The provider's slash commands, listed while a `/command` is typed.
  /// Null: no list.
  final Future<List<SlashCommand>> Function()? loadCommands;

  /// Changes when [loadCommands] would load something else (another
  /// provider or folder).
  final String commandsKey;

  /// The recognizer behind the mic button; tests pass a fake.
  final SpeechEngine? speechEngine;

  /// Stops the running turn. Null when nothing is running.
  final VoidCallback? onStop;

  /// Sends the message after the running turn finishes. Null when nothing
  /// is running, since Send already does that.
  final VoidCallback? onQueue;

  /// Messages already waiting for the running turn to end.
  final List<String> queued;
  final ValueChanged<int>? onRemoveQueued;

  /// Phone layout: the field grows to fewer lines so the transcript keeps
  /// room above it while the keyboard is up.
  final bool compact;
  final TextEditingController controller;
  final List<String> attachedPaths;
  final Widget pickers;

  /// `null` while an attachment uploads; the button shows a spinner.
  final VoidCallback? onAttach;
  final ValueChanged<String> onRemoveAttachment;
  final VoidCallback onSubmit;

  @override
  State<ConversationComposer> createState() => _ConversationComposerState();
}

class _ConversationComposerState extends State<ConversationComposer> {
  /// Bar widths below this show Stop, Queue and Send now as icons.
  static const _iconOnlyBelow = 440.0;

  /// Bar widths below this put the pickers above the action buttons.
  static const _stackBelow = 300.0;

  final _field = FocusNode(debugLabel: 'composer text');

  /// Desktop puts the cursor in the box on its own; phones would pop up the
  /// keyboard, so they wait to be tapped.
  bool get _autoFocus => switch (defaultTargetPlatform) {
    TargetPlatform.macOS ||
    TargetPlatform.windows ||
    TargetPlatform.linux => true,
    _ => false,
  };

  @override
  void initState() {
    super.initState();
    _focusSoon();
  }

  @override
  void didUpdateWidget(ConversationComposer old) {
    super.didUpdateWidget(old);
    // A different conversation has its own draft; start typing in it.
    if (old.controller != widget.controller) _focusSoon();
  }

  void _focusSoon() {
    if (!_autoFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _field.requestFocus();
    });
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  /// Runs [action], keeping focus in the text box on desktop and unfocusing
  /// on mobile so Android/iOS IME composing (e.g. voice dictation) closes
  /// cleanly instead of re-injecting just-sent text into the cleared field.
  VoidCallback? _keepingFocus(VoidCallback? action) {
    if (action == null) return null;
    return () {
      action();
      if (!mounted) return;
      if (_autoFocus) {
        _field.requestFocus();
      } else {
        _field.unfocus();
      }
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final controller = widget.controller;
    final compact = widget.compact;
    final attachedPaths = widget.attachedPaths;
    final queued = widget.queued;
    final onRemoveAttachment = widget.onRemoveAttachment;
    final onRemoveQueued = widget.onRemoveQueued;
    final onAttach = widget.onAttach;
    final onQueue = _keepingFocus(widget.onQueue);
    final onSubmit = _keepingFocus(widget.onSubmit)!;
    final pickers = widget.pickers;
    final loadCommands = widget.loadCommands;
    final input = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: _field,
            minLines: 1,
            maxLines: compact ? 4 : 8,
            style: const TextStyle(fontSize: 13, height: 1.5),
            decoration: InputDecoration(
              hintText: 'Assign development work...',
              // A wrapped hint would make the box taller on phones.
              hintMaxLines: 1,
              hintStyle: TextStyle(color: scheme.outline, fontSize: 13),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 6),
            ),
            onSubmitted: (_) => onSubmit(),
          ),
        ),
        // Dictation into the box; tapping it keeps the cursor there.
        ExcludeFocus(
          child: SpeechInputButton(
            controller: controller,
            engine: widget.speechEngine,
          ),
        ),
      ],
    );
    return Container(
      margin: compact
          ? const EdgeInsets.fromLTRB(8, 4, 8, 8)
          : const EdgeInsets.fromLTRB(12, 4, 12, 12),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      // ⌘↩ sends from anywhere in the composer, not only the text box.
      child: SendShortcuts(
        controller: controller,
        onSubmit: onSubmit,
        onQueue: onQueue,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (attachedPaths.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final path in attachedPaths)
                      InputChip(
                        avatar: const Icon(Icons.attach_file, size: 12),
                        label: Text(
                          FileNames.of(path),
                          style: const TextStyle(fontSize: 11),
                        ),
                        visualDensity: VisualDensity.compact,
                        onDeleted: () => onRemoveAttachment(path),
                      ),
                  ],
                ),
              ),
            if (queued.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (var i = 0; i < queued.length; i++)
                      InputChip(
                        avatar: const Icon(Icons.schedule, size: 12),
                        label: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 220),
                          child: Text(
                            'Queued: ${queued[i]}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        tooltip: queued[i],
                        visualDensity: VisualDensity.compact,
                        onDeleted: onRemoveQueued == null
                            ? null
                            : () => onRemoveQueued(i),
                      ),
                  ],
                ),
              ),
            if (loadCommands == null)
              input
            else
              SlashCommandMenu(
                controller: controller,
                loadCommands: loadCommands,
                commandsKey: widget.commandsKey,
                maxHeight: compact ? 160 : 240,
                child: input,
              ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, box) {
                // The action buttons never take focus from the text box.
                final actions = ExcludeFocus(
                  child: ComposerActionButtons(
                    onAttach: onAttach,
                    onStop: _keepingFocus(widget.onStop),
                    onQueue: onQueue,
                    onSubmit: onSubmit,
                    // A phone while a turn runs: labels would squeeze
                    // the model pickers down to nothing.
                    iconOnly: box.maxWidth < _iconOnlyBelow,
                  ),
                );
                // Too narrow for a picker beside the buttons (a split
                // window): the pickers get their own line above them.
                if (box.maxWidth < _stackBelow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      pickers,
                      const SizedBox(height: 6),
                      Align(alignment: Alignment.centerRight, child: actions),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: pickers),
                    actions,
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
