import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The list of the provider's slash commands shown above the composer's
/// text box while the text is a `/` and the start of a command name.
///
/// ↑/↓ choose, Tab or Enter fill the command in (with a space, ready for
/// arguments), Esc hides the list. A click fills it in too. Commands are
/// loaded the first time `/` is typed and again when [commandsKey] changes
/// (another provider or folder).
class SlashCommandMenu extends StatefulWidget {
  const SlashCommandMenu({
    super.key,
    required this.controller,
    required this.loadCommands,
    required this.commandsKey,
    required this.child,
    this.maxHeight = 240,
  });

  final TextEditingController controller;
  final Future<List<SlashCommand>> Function() loadCommands;

  /// Identifies what [loadCommands] loads, e.g. provider and folder.
  final String commandsKey;

  /// The text box; its key presses pass through here first.
  final Widget child;
  final double maxHeight;

  @override
  State<SlashCommandMenu> createState() => _SlashCommandMenuState();
}

class _SlashCommandMenuState extends State<SlashCommandMenu> {
  static final _typingName = RegExp(r'^/([\w:.-]*)$');

  List<SlashCommand>? _commands;
  Future<void>? _loading;
  String? _loadedKey;
  int _selected = 0;

  /// The text when Esc was pressed; the list stays hidden until it changes.
  String? _dismissedAt;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
  }

  @override
  void didUpdateWidget(SlashCommandMenu old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onText);
      widget.controller.addListener(_onText);
    }
    if (old.commandsKey != widget.commandsKey) {
      _commands = null;
      _loading = null;
      _loadedKey = null;
      _selected = 0;
      _onText();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  String? get _query {
    final text = widget.controller.text;
    if (text == _dismissedAt) return null;
    return _typingName.firstMatch(text)?.group(1);
  }

  void _onText() {
    if (_dismissedAt != null && widget.controller.text != _dismissedAt) {
      _dismissedAt = null;
    }
    // A fresh `/` asks again when the last lookup found nothing (the Host
    // was offline, or the CLI was installed since).
    final retry =
        widget.controller.text == '/' &&
        _commands != null &&
        _commands!.isEmpty;
    if (_query != null && (_loading == null || retry)) _load();
    if (mounted) setState(() => _selected = 0);
  }

  void _load() {
    final key = widget.commandsKey;
    _loading = widget
        .loadCommands()
        .catchError((Object _) => const <SlashCommand>[])
        .then((commands) {
          if (!mounted || key != widget.commandsKey) return;
          setState(() {
            _commands = commands;
            _loadedKey = key;
          });
        });
  }

  /// Names starting with the query first, then names containing it.
  List<SlashCommand> get _matches {
    final query = _query?.toLowerCase();
    final commands = _commands;
    if (query == null || commands == null) return const [];
    final starts = <SlashCommand>[];
    final contains = <SlashCommand>[];
    for (final c in commands) {
      final name = c.name.toLowerCase();
      if (name.startsWith(query)) {
        starts.add(c);
      } else if (name.contains(query)) {
        contains.add(c);
      }
    }
    return [...starts, ...contains];
  }

  void _accept(SlashCommand command) {
    final text = '/${command.name} ';
    widget.controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final matches = _matches;
    if (matches.isEmpty) return KeyEventResult.ignored;
    final hasModifier =
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isShiftPressed;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown) {
      setState(() => _selected = (_selected + 1) % matches.length);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      setState(
        () => _selected = (_selected - 1 + matches.length) % matches.length,
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      setState(() => _dismissedAt = widget.controller.text);
      return KeyEventResult.handled;
    }
    // ⌘↩ still sends what is typed.
    if (!hasModifier &&
        (key == LogicalKeyboardKey.tab ||
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter)) {
      _accept(matches[_selected.clamp(0, matches.length - 1)]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final field = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: widget.child,
    );
    if (_query == null) return field;
    final loaded = _commands != null && _loadedKey == widget.commandsKey;
    final matches = _matches;
    if (loaded && matches.isEmpty) return field;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: const Key('slash-command-menu'),
          margin: const EdgeInsets.only(bottom: 6),
          constraints: BoxConstraints(maxHeight: widget.maxHeight),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: !loaded
              ? const Padding(
                  padding: EdgeInsets.all(10),
                  child: Text(
                    'Loading commands…',
                    style: TextStyle(fontSize: 12),
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: matches.length,
                  itemBuilder: (context, i) => _CommandRow(
                    command: matches[i],
                    selected: i == _selected,
                    onTap: () => _accept(matches[i]),
                  ),
                ),
        ),
        field,
      ],
    );
  }
}

class _CommandRow extends StatelessWidget {
  const _CommandRow({
    required this.command,
    required this.selected,
    required this.onTap,
  });

  final SlashCommand command;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final row = InkWell(
      // Keeps the cursor in the text box.
      canRequestFocus: false,
      onTap: onTap,
      child: Container(
        color: selected ? scheme.secondaryContainer : null,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '/${command.name}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (command.argumentHint.isNotEmpty)
                TextSpan(
                  text: ' ${command.argumentHint}',
                  style: TextStyle(color: scheme.outline),
                ),
              if (command.description.isNotEmpty)
                TextSpan(
                  text: '  ${command.description}',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12),
        ),
      ),
    );
    if (!selected) return row;
    // The chosen row stays in view while ↑/↓ move through a long list.
    return _EnsureVisible(child: row);
  }
}

class _EnsureVisible extends StatefulWidget {
  const _EnsureVisible({required this.child});
  final Widget child;

  @override
  State<_EnsureVisible> createState() => _EnsureVisibleState();
}

class _EnsureVisibleState extends State<_EnsureVisible> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
