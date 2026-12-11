import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/setup/install_recipes.dart';
import 'package:codefusion_host/src/setup/tool_locator.dart';
import 'package:core/io.dart';

/// Runs a setup tool's vendor installer ([InstallRecipes]) for the setup
/// screen, one install per tool at a time, and reports its output as it
/// comes. The Host owns the process, so closing the app doesn't stop it.
class SetupInstaller {
  SetupInstaller({
    required this.locator,
    List<InstallRecipe> Function(String id)? recipesFor,
    Map<String, String>? environment,
    this.timeout = const Duration(minutes: 15),
  }) : _recipesFor =
           recipesFor ??
           ((id) => InstallRecipes.forTool(
             id,
             isWindows: Platform.isWindows,
             isMacOS: Platform.isMacOS,
           )),
       _environment = environment ?? Platform.environment;

  /// Finds each recipe's runner; also the one the setup checks use, so
  /// [ToolLocator.reset] after an install lets them see the new tool.
  final ToolLocator locator;
  final Duration timeout;
  final List<InstallRecipe> Function(String id) _recipesFor;
  final Map<String, String> _environment;
  final Map<String, Process> _running = {};

  /// Escape codes (colours, cursor moves) a terminal would interpret.
  static final _ansi = RegExp(r'\x1B\[[0-9;?]*[ -/]*[@-~]|\x1B\][^\x07]*\x07');

  bool isRunning(String id) => _running.containsKey(id);

  /// The first recipe for [id] whose runner this computer has, with the
  /// runner's path; `null` when nothing here can install it.
  Future<({InstallRecipe recipe, String runner})?> plan(String id) async {
    for (final recipe in _recipesFor(id)) {
      final runner = await locator.find(recipe.runner);
      if (runner != null) return (recipe: recipe, runner: runner);
    }
    return null;
  }

  /// Runs [id]'s installer, passing its output (escape codes removed) to
  /// [onOutput]. Throws [StateError] when one is already running for [id]
  /// or nothing here can install it.
  Future<({int exitCode, bool cancelled, InstallRecipe recipe})> install(
    String id,
    void Function(String text) onOutput,
  ) async {
    if (isRunning(id)) throw StateError('$id is already installing.');
    final planned = await plan(id);
    if (planned == null) {
      throw StateError('$id cannot be installed automatically here.');
    }
    final command = ProcessCommand.resolve(planned.runner, planned.recipe.args);
    final process = await Process.start(
      command.executable,
      command.arguments,
      environment: command.environmentFor({
        ..._environment,
        // Plain output: it is shown as text, not in a terminal.
        'NO_COLOR': '1',
        'TERM': 'dumb',
      }),
      runInShell: false,
    );
    _running[id] = process;
    var cancelled = false;
    try {
      // Nobody can answer a prompt: an installer that asks gets "no".
      unawaited(process.stdin.close().catchError((_) {}));
      void forward(String chunk) {
        final text = chunk.replaceAll(_ansi, '');
        if (text.isNotEmpty) onOutput(text);
      }

      final done = Future.wait([
        process.stdout
            .transform(const Utf8Decoder(allowMalformed: true))
            .forEach(forward),
        process.stderr
            .transform(const Utf8Decoder(allowMalformed: true))
            .forEach(forward),
      ]);
      int exitCode;
      try {
        exitCode = await process.exitCode.timeout(timeout);
      } on TimeoutException {
        ProcessStopper.stop(process, force: true);
        onOutput(
          '\nStopped: the installer ran longer than '
          '${timeout.inMinutes} minutes.\n',
        );
        exitCode = await process.exitCode;
      }
      await done;
      cancelled = !_running.containsKey(id);
      return (exitCode: exitCode, cancelled: cancelled, recipe: planned.recipe);
    } finally {
      _running.remove(id);
      locator.reset();
    }
  }

  /// Stops [id]'s installer, and everything it started; false when none
  /// is running.
  bool cancel(String id) {
    final process = _running.remove(id);
    if (process == null) return false;
    ProcessStopper.stop(process, force: true);
    return true;
  }

  /// Stops every running installer (the Host is shutting down).
  void dispose() {
    for (final id in _running.keys.toList()) {
      cancel(id);
    }
  }
}
