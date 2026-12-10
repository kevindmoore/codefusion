import 'dart:async';
import 'dart:io';

import 'package:codefusion/services/host_launch_state.dart';
import 'package:codefusion/services/host_service_channel.dart';
import 'package:codefusion/services/login_shell_path.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signals/signals_flutter.dart';

/// Starts a detached process; replaceable in tests. Returns its pid.
typedef HostProcessStarter = Future<int> Function(
  String executable,
  List<String> args,
  Map<String, String> environment,
  String workingDirectory,
);

/// Starts the CodeFusion Host bundled in the macOS app, so nobody has to run
/// a script first.
///
/// On launch it asks `/health` whether a Host already answers (for example
/// one started by `scripts/restart_dev.sh` or the login item) and uses it.
/// Otherwise it starts `Contents/Helpers/CodeFusionHost/bin/codefusion_host`
/// detached, with the user's login-shell `PATH`, its output appended to
/// `~/.codefusion/host.log`, and waits for `/health`. The detached Host keeps
/// running after the app quits unless [keepRunning] is off.
///
/// Without a bundled Host (mobile, tests, some dev runs) or with a Host on
/// another machine it does nothing: [state] stays
/// [HostLaunchState.unavailable].
class HostLauncher {
  HostLauncher({
    required Uri hostUri,
    String? bundledHostPath,
    bool detectBundledHost = true,
    LoginShellPath? loginShellPath,
    Future<bool> Function(Uri health)? healthCheck,
    HostProcessStarter? startProcess,
    Future<List<int>> Function(int port)? listeningPids,
    void Function(int pid)? terminate,
    void Function(int pid)? forceKill,
    Future<String?> Function(int pid)? processCommand,
    Future<bool> Function(String host, int port)? portInUse,
    DateTime Function()? clock,
    Future<void> Function(Duration)? sleep,
    Future<SharedPreferences> Function()? prefsProvider,
    HostServiceChannel? native,
    Map<String, String>? environment,
    this.startTimeout = const Duration(seconds: 15),
    this.stopTimeout = const Duration(seconds: 10),
    this.pollInterval = const Duration(milliseconds: 250),
  }) : _env = environment ?? Platform.environment,
       _path = loginShellPath ?? LoginShellPath(),
       _healthCheck = healthCheck ?? _httpHealthCheck,
       _startProcess = startProcess ?? _startDetached,
       _listeningPids = listeningPids ?? _lsofPids,
       _terminate = terminate ?? _sigterm,
       _forceKill = forceKill ?? _sigkill,
       _processCommand = processCommand ?? _psCommand,
       _portInUse = portInUse ?? _connects,
       _now = clock ?? DateTime.now,
       _sleep = sleep ?? _delay,
       _prefsProvider = prefsProvider ?? SharedPreferences.getInstance,
       native = native ?? HostServiceChannel() {
    executable =
        bundledHostPath ?? (detectBundledHost ? _findBundledHost() : null);
    final local = const {
      '127.0.0.1',
      'localhost',
      '::1',
    }.contains(hostUri.host);
    port = hostUri.hasPort ? hostUri.port : 7420;
    healthUri = Uri(
      scheme: 'http',
      host: hostUri.host,
      port: port,
      path: '/health',
    );
    isAvailable = executable != null && local;
    state.value = isAvailable
        ? HostLaunchState.unknown
        : HostLaunchState.unavailable;
  }

  static const keepRunningKey = 'host_keep_running_v1';

  /// The bundled Host, relative to the app's `Contents` folder.
  static const bundledRelativePath =
      'Helpers/CodeFusionHost/bin/codefusion_host';

  final Map<String, String> _env;
  final LoginShellPath _path;
  final Future<bool> Function(Uri health) _healthCheck;
  final HostProcessStarter _startProcess;
  final Future<List<int>> Function(int port) _listeningPids;
  final void Function(int pid) _terminate;
  final void Function(int pid) _forceKill;

  /// The command a pid runs (`ps -o comm=`), or `null` when none runs.
  final Future<String?> Function(int pid) _processCommand;

  /// Whether something accepts connections on the port.
  final Future<bool> Function(String host, int port) _portInUse;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _sleep;
  final Future<SharedPreferences> Function() _prefsProvider;
  final HostServiceChannel native;
  final Duration startTimeout;

  /// How long a restart waits for the old Host to exit after SIGTERM
  /// before SIGKILL. Its shutdown closes each client (up to ~5 s apiece)
  /// before the port.
  final Duration stopTimeout;
  final Duration pollInterval;

  /// The bundled Host executable, or `null` when this app has none.
  late final String? executable;
  late final int port;
  late final Uri healthUri;

  /// Whether this app can start a Host (a bundled one, for a local Host).
  late final bool isAvailable;

  final state = signal<HostLaunchState>(HostLaunchState.unavailable);

  /// Why the last start failed, for the UI.
  final lastError = signal<String?>(null);

  /// "Keep CodeFusion Host running after you quit" (default on).
  final keepRunning = signal<bool>(true);

  /// The Host this app started in this session, if any.
  int? startedPid;

  Future<bool>? _busy;
  Future<void>? _startup;

  /// Done when the launch check (and any start) finished; the app connects
  /// after it. Completes at once when nothing was started.
  Future<void> get startup => _startup ?? Future<void>.value();

  /// Loads settings and starts the Host if none answers. Safe to call more
  /// than once.
  Future<void> startOnLaunch() => _startup ??= () async {
    if (!isAvailable) return;
    try {
      final prefs = await _prefsProvider();
      keepRunning.value = prefs.getBool(keepRunningKey) ?? true;
    } catch (_) {
      // Keep the default.
    }
    await ensureRunning();
  }();

  /// Makes sure a Host answers `/health`, starting the bundled one if
  /// needed. Returns whether one answers.
  Future<bool> ensureRunning() {
    if (!isAvailable) return Future.value(false);
    return _busy ??= _ensureRunning().whenComplete(() => _busy = null);
  }

  /// Re-checks `/health` (e.g. after the connection dropped) so the UI can
  /// say the Host isn't running. Does nothing while starting.
  Future<void> refreshStatus() async {
    if (!isAvailable || _busy != null) return;
    final ok = await _healthy();
    await _forgetIfExited();
    if (_busy != null) return;
    state.value = ok ? HostLaunchState.running : HostLaunchState.stopped;
  }

  /// Stops whichever Host listens on [port] (the bundled one or a dev
  /// Host) and starts the bundled one. Reports success only when the new
  /// Host answers, not a dying old one.
  Future<bool> restart() async {
    if (!isAvailable) return false;
    await _busy?.catchError((_) => false);
    final done = Completer<bool>();
    _busy = done.future;
    try {
      state.value = HostLaunchState.checking;
      if (!await _stopAll()) {
        lastError.value =
            'The old Host did not stop: port $port is still in use.';
        state.value = HostLaunchState.failed;
        done.complete(false);
        return false;
      }
      final ok = await _start();
      done.complete(ok);
      return ok;
    } catch (e) {
      lastError.value = '$e';
      state.value = HostLaunchState.failed;
      done.complete(false);
      return false;
    } finally {
      _busy = null;
    }
  }

  /// Stops whichever Host listens on [port] (the bundled one or a dev
  /// Host), for "Quit and stop Host". `false` when the port is still taken
  /// afterwards.
  Future<bool> stop() async {
    if (!isAvailable) return false;
    await _busy?.catchError((_) => false);
    final done = Completer<bool>();
    _busy = done.future;
    try {
      final ok = await _stopAll();
      if (ok) {
        state.value = HostLaunchState.stopped;
      } else {
        lastError.value = 'The Host did not stop: port $port is still in use.';
      }
      done.complete(ok);
      return ok;
    } catch (e) {
      lastError.value = '$e';
      done.complete(false);
      return false;
    } finally {
      _busy = null;
    }
  }

  /// Asks every Host on [port], and the one this app started, to stop,
  /// and waits for them (killing what ignores the request).
  Future<bool> _stopAll() async {
    // A pid this app started long ago may now be another program.
    final ours = await _startedHostPid();
    final pids = {...await _listeningPids(port), ?ours};
    for (final pid in pids) {
      _terminate(pid);
    }
    startedPid = null;
    await _syncStopOnQuit();
    return _waitStopped(pids);
  }

  /// Saves "keep running after quit"; off makes the app stop the Host it
  /// started when it quits.
  Future<void> setKeepRunning(bool value) async {
    keepRunning.value = value;
    try {
      final prefs = await _prefsProvider();
      await prefs.setBool(keepRunningKey, value);
    } catch (_) {
      // Still applies for this session.
    }
    await _syncStopOnQuit();
  }

  Future<bool> _ensureRunning() async {
    state.value = HostLaunchState.checking;
    if (await _healthy()) {
      state.value = HostLaunchState.running;
      return true;
    }
    return _start();
  }

  Future<bool> _start() async {
    state.value = HostLaunchState.starting;
    lastError.value = null;
    try {
      final home = _env['HOME'] ?? '';
      final dataDir = Directory('$home/.codefusion');
      if (!dataDir.existsSync()) dataDir.createSync(recursive: true);
      final logPath = '${dataDir.path}/host.log';
      rotateLog(logPath);
      final pid = await _startProcess(
        // An explicit shell with a fixed script (no user input) only
        // appends the Host's stdout/stderr to the log, then becomes the
        // Host (`exec`), so the pid is the Host's.
        '/bin/sh',
        ['-c', r'exec "$0" >>"$1" 2>&1', executable!, logPath],
        {
          'PATH': await _path.resolve(),
          'CODEFUSION_HOST_PORT': '$port',
          // The Host need not ask the login shell again.
          'CODEFUSION_LOGIN_PATH_RESOLVED': '1',
        },
        home.isEmpty ? Directory.current.path : home,
      );
      startedPid = pid;
      await _syncStopOnQuit();
      final deadline = _now().add(startTimeout);
      String? error;
      DateTime? answeredAt;
      while (_now().isBefore(deadline)) {
        final healthy = await _healthy();
        // Checked after /health: a Host that answered while ours had
        // already exited (port taken, exit 2) is not ours.
        if (await _processCommand(pid) == null) {
          error = healthy
              ? 'Another Host answers on port $port; the new one exited. '
                    'See ~/.codefusion/host.log.'
              : 'The Host exited right after starting. '
                    'See ~/.codefusion/host.log.';
          break;
        }
        if (healthy) {
          final listens = await _listensOnPort(pid);
          answeredAt ??= _now();
          // Ours owns the port, or (listeners unknown) it kept running
          // well past the time a Host takes to fail to bind.
          if (listens == true ||
              (listens == null &&
                  _now().difference(answeredAt) >= _confirmWindow)) {
            state.value = HostLaunchState.running;
            return true;
          }
        }
        await _sleep(pollInterval);
      }
      lastError.value =
          error ??
          "The Host didn't answer within ${startTimeout.inSeconds} s. "
              'See ~/.codefusion/host.log.';
      await _forgetIfExited();
    } catch (e) {
      lastError.value = 'Could not start the Host: $e';
    }
    state.value = HostLaunchState.failed;
    return false;
  }

  /// How long a new Host must keep running after `/health` answers when
  /// the port's listeners can't be listed.
  static const _confirmWindow = Duration(seconds: 2);

  /// Whether [pid] is the one listening on [port]; `null` when the
  /// listeners can't be listed.
  Future<bool?> _listensOnPort(int pid) async {
    try {
      final pids = await _listeningPids(port);
      return pids.isEmpty ? null : pids.contains(pid);
    } catch (_) {
      return null;
    }
  }

  /// Waits until every pid in [pids] has exited and nothing listens on
  /// [port]; SIGKILLs what is left after [stopTimeout]. `false` when the
  /// port is still taken after that.
  Future<bool> _waitStopped(Set<int> pids) async {
    var deadline = _now().add(stopTimeout);
    var killed = false;
    while (true) {
      final alive = [
        for (final pid in pids)
          if (await _processCommand(pid) != null) pid,
      ];
      if (alive.isEmpty && !await _portBusy()) return true;
      if (!_now().isBefore(deadline)) {
        if (killed) return false;
        alive.forEach(_forceKill);
        killed = true;
        deadline = _now().add(const Duration(seconds: 3));
      }
      await _sleep(pollInterval);
    }
  }

  Future<bool> _portBusy() async {
    try {
      return await _portInUse(healthUri.host, port);
    } catch (_) {
      return false;
    }
  }

  /// [startedPid] when that process still runs the bundled Host, else
  /// `null` (and it is forgotten): the pid may have been reused.
  Future<int?> _startedHostPid() async {
    final pid = startedPid;
    if (pid == null) return null;
    final command = await _processCommand(pid);
    final name = executable?.split('/').last ?? 'codefusion_host';
    if (command != null && command.trim().split('/').last == name) return pid;
    startedPid = null;
    await _syncStopOnQuit();
    return null;
  }

  /// Forgets [startedPid] once that process has exited, so nothing later
  /// signals a reused pid.
  Future<void> _forgetIfExited() async {
    final pid = startedPid;
    if (pid == null || await _processCommand(pid) != null) return;
    if (startedPid != pid) return;
    startedPid = null;
    await _syncStopOnQuit();
  }

  Future<void> _syncStopOnQuit() async {
    try {
      await native.setStopOnQuitPid(keepRunning.value ? null : startedPid);
    } catch (_) {
      // Not fatal: the Host then just keeps running.
    }
  }

  Future<bool> _healthy() async {
    try {
      return await _healthCheck(healthUri);
    } catch (_) {
      return false;
    }
  }

  /// Moves [logPath] to `host.log.1` once it reaches [maxBytes], like the
  /// Host and `scripts/restart_dev.sh` do, before the Host appends to it.
  static void rotateLog(String logPath, {int maxBytes = 5 * 1024 * 1024}) {
    final log = File(logPath);
    try {
      if (log.existsSync() && log.lengthSync() >= maxBytes) {
        log.renameSync('$logPath.1');
      }
    } catch (_) {
      // A log that can't rotate must not stop the Host from starting.
    }
  }

  static String? _findBundledHost() {
    if (!Platform.isMacOS) return null;
    // .../CodeFusion.app/Contents/MacOS/CodeFusion
    final contents = File(Platform.resolvedExecutable).parent.parent;
    final exe = File('${contents.path}/$bundledRelativePath');
    return exe.existsSync() ? exe.path : null;
  }

  static Future<bool> _httpHealthCheck(Uri health) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 1);
    try {
      final request = await client.getUrl(health);
      final response = await request.close().timeout(
        const Duration(seconds: 2),
      );
      await response.drain<void>();
      return response.statusCode == 200;
    } finally {
      client.close(force: true);
    }
  }

  static Future<int> _startDetached(
    String executable,
    List<String> args,
    Map<String, String> environment,
    String workingDirectory,
  ) async {
    final proc = await Process.start(
      executable,
      args,
      environment: environment,
      workingDirectory: workingDirectory,
      runInShell: false,
      mode: ProcessStartMode.detached,
    );
    return proc.pid;
  }

  static Future<List<int>> _lsofPids(int port) async {
    final result = await Process.run('/usr/sbin/lsof', [
      '-nP',
      '-t',
      '-iTCP:$port',
      '-sTCP:LISTEN',
    ], runInShell: false);
    return [
      for (final line in '${result.stdout}'.split('\n'))
        ?int.tryParse(line.trim()),
    ];
  }

  static void _sigterm(int pid) => Process.killPid(pid, ProcessSignal.sigterm);

  static void _sigkill(int pid) => Process.killPid(pid, ProcessSignal.sigkill);

  static Future<void> _delay(Duration d) => Future<void>.delayed(d);

  static Future<String?> _psCommand(int pid) async {
    try {
      final result = await Process.run('/bin/ps', [
        '-p',
        '$pid',
        '-o',
        'comm=',
      ], runInShell: false);
      final command = '${result.stdout}'.trim();
      return result.exitCode == 0 && command.isNotEmpty ? command : null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> _connects(String host, int port) async {
    try {
      final socket = await Socket.connect(
        host,
        port,
        timeout: const Duration(milliseconds: 500),
      );
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }
}
