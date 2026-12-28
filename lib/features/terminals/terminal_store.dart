import 'dart:async';

import 'package:codefusion/features/terminals/terminal_clear.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:signals/signals_flutter.dart';
import 'package:xterm/xterm.dart';

/// The Terminal panel's state: the Host's shells and, for each, the screen
/// model that draws its output and sends keystrokes back.
class TerminalStore {
  TerminalStore(this.client);

  final HostClient client;

  /// Every shell the Host is running (or that has exited but is still open).
  final sessions = signal<List<TerminalInfo>>([]);

  /// The shell shown in the panel.
  final selectedId = signal<String?>(null);

  /// Why the last open failed, shown in the panel.
  final error = signal<String?>(null);

  /// True while a new shell is starting.
  final opening = signal<bool>(false);

  final _screens = <String, Terminal>{};
  final _sizes = <String, (int, int)>{};

  /// Shells closed here; their last output and exit are ignored.
  final _closed = <String>{};

  List<TerminalInfo> forProject(String? projectId) => [
    for (final s in sessions.value)
      if (s.projectId == projectId) s,
  ];

  /// The screen for shell [id], created on first use.
  Terminal screenFor(String id) => _screens.putIfAbsent(id, () {
    final screen = Terminal(maxLines: 10000);
    screen.onOutput = (data) => _send(() => client.terminalInput(id, data));
    screen.onResize = (cols, rows, _, _) {
      if (_sizes[id] == (cols, rows)) return;
      _sizes[id] = (cols, rows);
      _send(() => client.resizeTerminal(id, cols, rows));
    };
    return screen;
  });

  void _send(Future<void> Function() request) {
    if (!client.isConnected) return;
    // A shell that has just exited may refuse input; nothing to show.
    unawaited(request().catchError((Object _) {}));
  }

  Future<void> open(String projectId) async {
    if (opening.value) return;
    if (!client.isConnected) {
      error.value = 'Not connected to the Host.';
      return;
    }
    error.value = null;
    opening.value = true;
    try {
      final info = await client.openTerminal(projectId);
      // Output can arrive before the reply; the screen may already exist.
      screenFor(info.id);
      sessions.value = [...sessions.value, info];
      selectedId.value = info.id;
    } catch (e) {
      error.value = 'Could not open a terminal: $e';
    } finally {
      opening.value = false;
    }
  }

  /// Types [command] into the project's shell. By default it omits Enter so
  /// the command can be read and edited first; pass [execute] `true` to run it
  /// immediately. Opens a shell if the project has no running one. Returns
  /// false if no shell could be reached.
  Future<bool> typeCommand(
    String projectId,
    String command, {
    bool execute = false,
  }) async {
    final running = forProject(projectId).where((s) => s.isRunning).toList();
    var shell = running.where((s) => s.id == selectedId.value).firstOrNull;
    shell ??= running.lastOrNull;
    if (shell == null) {
      await open(projectId);
      shell = forProject(projectId).where((s) => s.isRunning).lastOrNull;
    }
    if (shell == null || !client.isConnected) return false;
    selectedId.value = shell.id;
    // Newlines would run the line; a command is typed as one line.
    final line = command
        .trim()
        .replaceAll(RegExp(r'\s*\\\r?\n\s*'), ' ')
        .replaceAll(RegExp(r'\s*\r?\n\s*'), ' ');
    try {
      await client.terminalInput(shell.id, execute ? '$line\r' : line);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Empties the screen and what has scrolled off it, keeping the line being
  /// typed on. Nothing is sent to the shell, so it works at once while a
  /// command is running. Returns false, changing nothing, when a full-screen
  /// program (an editor, a pager) is drawing the screen.
  bool clear(String id) {
    final screen = screenFor(id);
    if (screen.isUsingAltBuffer) return false;
    final kept = clearAboveCursor(screen);
    // The Host redraws from its own copy after a reconnect.
    _send(() => client.clearTerminal(id, keep: kept));
    return true;
  }

  Future<void> close(String id) async {
    final remaining = [
      for (final s in sessions.value)
        if (s.id != id) s,
    ];
    if (selectedId.value == id) {
      final closed = sessions.value.where((s) => s.id == id).firstOrNull;
      selectedId.value = remaining
          .where((s) => s.projectId == closed?.projectId)
          .lastOrNull
          ?.id;
    }
    sessions.value = remaining;
    _closed.add(id);
    _screens.remove(id);
    _sizes.remove(id);
    if (client.isConnected) {
      try {
        await client.closeTerminal(id);
      } catch (_) {
        // Already gone on the Host.
      }
    }
  }

  /// Picks up the Host's shells after (re)connecting and redraws each from
  /// the output the Host kept, since output sent while away was missed.
  Future<void> reattach() async {
    if (!client.isConnected) return;
    final listed = await client.listTerminals();
    _screens.clear();
    _sizes.clear();
    for (final (info, output) in listed) {
      screenFor(info.id).write(output);
      if (!info.isRunning) _writeExit(info);
    }
    sessions.value = [for (final (info, _) in listed) info];
    if (!sessions.value.any((s) => s.id == selectedId.value)) {
      selectedId.value = sessions.value.lastOrNull?.id;
    }
  }

  /// Applies a terminal output or exit event; false for any other event.
  bool applyEvent(HostEnvelope env) {
    final id = env.payload['terminalId'];
    if (id is! String) return false;
    if (_closed.contains(id)) return true;
    if (env.method == HostMethods.eventTerminalOutput) {
      screenFor(id).write((env.payload['data'] as String?) ?? '');
      return true;
    }
    if (env.method == HostMethods.eventTerminalExit) {
      final code = (env.payload['exitCode'] as int?) ?? 0;
      sessions.value = [
        for (final s in sessions.value)
          if (s.id == id) s.exited(code) else s,
      ];
      final info = sessions.value.where((s) => s.id == id).firstOrNull;
      if (info != null) _writeExit(info);
      return true;
    }
    return false;
  }

  void _writeExit(TerminalInfo info) => screenFor(
    info.id,
  ).write('\r\n\x1b[2m[Process exited with code ${info.exitCode}]\x1b[0m\r\n');
}
