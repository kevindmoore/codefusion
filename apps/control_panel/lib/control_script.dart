import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Result of running a control action.
typedef ScriptResult = ({int exitCode, String output});

/// Executes a control command (`start`, `stop`, `server-start`, `status`...).
typedef ScriptRunner = Future<ScriptResult> Function(String command);

/// Actions supported by `codefusion_ctl.sh`.
enum ControlAction {
  serverStart('server-start', 'Starting the server…'),
  serverStop('server-stop', 'Stopping the server…'),
  serverRestart('server-restart', 'Restarting the server…'),
  appStart('app-start', 'Starting the app…'),
  appStop('app-stop', 'Stopping the app…'),
  appRestart('app-restart', 'Restarting the app…'),
  appHotRestart('app-hot-restart', 'Hot restarting the app…'),
  startAll('start', 'Starting server and app…'),
  restartAll('restart', 'Restarting server and app…'),
  stopAll('stop', 'Stopping app and server…');

  const ControlAction(this.command, this.progress);
  final String command;
  final String progress;
}

/// Finds the CodeFusion checkout root (`services/host/bin/codefusion_host.dart`):
/// `CODEFUSION_ROOT` if set, otherwise the nearest folder above this app's
/// executable or the working directory (the panel lives in
/// `apps/control_panel` inside the checkout).
String? findCheckout({
  Map<String, String>? environment,
  List<String>? startPaths,
}) {
  final env = environment ?? Platform.environment;
  final sep = Platform.pathSeparator;
  bool isCheckout(String dir) =>
      File('$dir${sep}services${sep}host${sep}bin${sep}codefusion_host.dart')
          .existsSync();
  final fromEnv = env['CODEFUSION_ROOT'];
  if (fromEnv != null && isCheckout(fromEnv)) return fromEnv;
  for (final start
      in startPaths ?? [Platform.resolvedExecutable, Directory.current.path]) {
    var dir = Directory(start);
    while (true) {
      if (isCheckout(dir.path)) return dir.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
  }
  return null;
}

/// State behind the panel: whether the Host ("server") and the app are up,
/// which action is running, and what it last said.
class ControlPanelController extends ChangeNotifier {
  ControlPanelController(
    this._run, {
    this.pollEvery = const Duration(seconds: 3),
  });

  final ScriptRunner _run;
  final Duration pollEvery;
  Timer? _timer;

  /// Null until the first status check answers.
  bool? serverUp;
  bool? appUp;
  bool appStarting = false;

  /// Whether the running app can be hot restarted; null where that isn't
  /// supported (Windows).
  bool? canHotRestart;

  /// The action in progress, if any. Buttons are disabled meanwhile.
  ControlAction? busy;

  /// The last line the script printed, or an error.
  String message = '';
  bool failed = false;

  void startPolling() {
    unawaited(refresh());
    _timer ??= Timer.periodic(pollEvery, (_) {
      if (busy == null) unawaited(refresh());
    });
  }

  Future<void> refresh() async {
    try {
      final r = await _run('status');
      final out = r.output;
      final server = RegExp(r'server=(up|down)').firstMatch(out)?.group(1);
      final app = RegExp(r'app=(up|down|starting)').firstMatch(out)?.group(1);
      if (server == null || app == null) return;
      serverUp = server == 'up';
      appUp = app == 'up';
      appStarting = app == 'starting';
      final hot = RegExp(r'hot=(yes|no)').firstMatch(out)?.group(1);
      canHotRestart = hot == null ? null : hot == 'yes';
      final error = RegExp(r'app-error=(.+)').firstMatch(out)?.group(1);
      if (error != null) {
        message = error.trim();
        failed = true;
      }
      notifyListeners();
    } catch (_) {
      // A failed check leaves the last known state.
    }
  }

  Future<void> run(ControlAction action) async {
    if (busy != null) return;
    busy = action;
    message = action.progress;
    failed = false;
    notifyListeners();
    try {
      final r = await _run(action.command);
      final lines = r.output
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      failed = r.exitCode != 0;
      message = lines.isEmpty
          ? (failed ? 'Failed (exit ${r.exitCode}).' : 'Done.')
          : lines.last;
    } catch (e) {
      failed = true;
      message = 'Could not run the script: $e';
    } finally {
      await refresh();
      busy = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
