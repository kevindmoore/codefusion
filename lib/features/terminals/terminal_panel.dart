import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/terminals/terminal_clipboard.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';
import 'package:xterm/xterm.dart';

/// Shells in the selected project's folder, one tab each. The Host runs
/// them, so they keep going while the panel is hidden or the app reconnects.
class TerminalPanel extends StatelessWidget {
  const TerminalPanel({super.key, required this.store});

  final WorkspaceStore store;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final terminals = store.terminals;
        final project = store.selectedProject.value;
        if (!store.isConnected.value) {
          return const _Message('Connect to the Host to open a terminal.');
        }
        if (project == null) {
          return const _Message(
            'Select a project to open a terminal in its folder.',
          );
        }
        final shells = terminals.forProject(project.id);
        final selected =
            shells
                .where((s) => s.id == terminals.selectedId.value)
                .firstOrNull ??
            shells.lastOrNull;
        final opening = terminals.opening.value;
        final error = terminals.error.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TabStrip(
              store: store,
              shells: shells,
              selected: selected,
              opening: opening,
              onNew: () => terminals.open(project.id),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                child: Text(
                  error,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            Expanded(
              child: selected == null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FilledButton.icon(
                            onPressed: opening
                                ? null
                                : () => terminals.open(project.id),
                            icon: const Icon(Icons.terminal, size: 18),
                            label: const Text('Open Terminal'),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            project.rootPath,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    )
                  : _Screen(store: store, shell: selected),
            ),
          ],
        );
      },
    );
  }
}

class _TabStrip extends StatelessWidget {
  const _TabStrip({
    required this.store,
    required this.shells,
    required this.selected,
    required this.opening,
    required this.onNew,
  });

  final WorkspaceStore store;
  final List<TerminalInfo> shells;
  final TerminalInfo? selected;
  final bool opening;
  final VoidCallback onNew;

  void _clear(BuildContext context, String id) {
    if (store.terminals.clear(id)) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Quit the full-screen program first, then clear.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (i, shell) in shells.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 4,
                    ),
                    child: InputChip(
                      visualDensity: VisualDensity.compact,
                      selected: shell.id == selected?.id,
                      showCheckmark: false,
                      avatar: Icon(
                        Icons.terminal,
                        size: 14,
                        color: shell.isRunning ? null : scheme.outline,
                      ),
                      label: Text(
                        shell.isRunning
                            ? 'Terminal ${i + 1}'
                            : 'Terminal ${i + 1} (exited)',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () =>
                          store.terminals.selectedId.value = shell.id,
                      deleteButtonTooltipMessage: 'Close terminal',
                      onDeleted: () => store.terminals.close(shell.id),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Clear terminal',
            iconSize: 18,
            onPressed: selected == null
                ? null
                : () => _clear(context, selected!.id),
            icon: const Icon(Icons.cleaning_services_outlined),
          ),
          IconButton(
            tooltip: 'New terminal',
            iconSize: 18,
            onPressed: opening ? null : onNew,
            icon: opening
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

class _Screen extends StatefulWidget {
  const _Screen({required this.store, required this.shell});

  final WorkspaceStore store;
  final TerminalInfo shell;

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> {
  final _controller = TerminalController();
  TerminalClipboard? _clipboard;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final screen = widget.store.terminals.screenFor(shell.id);
    var clipboard = _clipboard;
    if (clipboard == null || !identical(clipboard.terminal, screen)) {
      clipboard = _clipboard = TerminalClipboard(screen, _controller);
    }
    return TerminalView(
      screen,
      // A new screen (after reconnecting) needs a fresh view.
      key: ObjectKey(screen),
      controller: _controller,
      onKeyEvent: clipboard.onKey,
      onSecondaryTapUp: clipboard.onRightClick,
      autofocus: true,
      // xterm's text-input client names no window, which Flutter on Windows
      // refuses ("view ID is null"), so no key would arrive. Reading the
      // keys directly works there; IME composition isn't available.
      hardwareKeyboardOnly: defaultTargetPlatform == TargetPlatform.windows,
      readOnly: !shell.isRunning,
      padding: const EdgeInsets.all(6),
      textStyle: const TerminalStyle(fontSize: 12.5),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}
