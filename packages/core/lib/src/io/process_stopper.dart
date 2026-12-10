import 'dart:io';

/// Stops a process and what it started, on every platform.
///
/// macOS/Linux: a signal (`SIGTERM`, or `SIGKILL` when [force]). Windows has
/// no signals, and ending a process there leaves its children running (an
/// agent's shell commands, a dev server), so the whole tree is ended with
/// `taskkill /T`.
abstract final class ProcessStopper {
  /// Asks [process] (and on Windows its children) to stop; [force] doesn't
  /// give it a chance to clean up. Returns whether the request was sent.
  static bool stop(Process process, {bool force = false}) =>
      stopPid(process.pid, force: force, process: process);

  /// Like [stop], for a process this one didn't start.
  static bool stopPid(int pid, {bool force = false, Process? process}) {
    if (Platform.isWindows) {
      // The polite form only reaches programs with a window; console
      // programs (CLIs, shells, dev servers) refuse it, so those are then
      // ended with /F, children included.
      for (final hard in force ? const [true] : const [false, true]) {
        try {
          final res = Process.runSync('taskkill', [
            '/PID',
            '$pid',
            '/T',
            if (hard) '/F',
          ]);
          if (res.exitCode == 0) return true;
        } on ProcessException {
          // No taskkill (very unusual): fall back to ending the one process.
          break;
        }
      }
      return process?.kill() ?? Process.killPid(pid);
    }
    final signal = force ? ProcessSignal.sigkill : ProcessSignal.sigterm;
    return process?.kill(signal) ?? Process.killPid(pid, signal);
  }

  /// The "hang up" a closing terminal sends. Windows has no `SIGHUP`, so
  /// there it is a normal [stop].
  static bool hangUp(Process process) {
    if (Platform.isWindows) return stop(process);
    return process.kill(ProcessSignal.sighup);
  }
}
