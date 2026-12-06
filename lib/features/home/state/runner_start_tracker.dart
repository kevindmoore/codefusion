import 'dart:async';

import 'package:core/core.dart';
import 'package:signals/signals_flutter.dart';

/// Which runners were started but have not finished starting up, so the UI
/// can show progress instead of a button that seems to do nothing.
///
/// A start ends when the runner is ready (Flutter: "App started"; others: a
/// local address appears in the output), stops running, or a time limit
/// passes, so a runner that prints nothing never shows progress forever.
class RunnerStartTracker {
  RunnerStartTracker({
    this.flutterLimit = const Duration(minutes: 5),
    this.otherLimit = const Duration(seconds: 15),
  });

  final Duration flutterLimit;
  final Duration otherLimit;

  /// Ids of runners that are starting now.
  final starting = signal<Set<String>>({});

  final _timers = <String, Timer>{};
  final _flutter = <String>{};

  static final _localUrl = RegExp(
    r'https?://(?:localhost|127\.0\.0\.1|0\.0\.0\.0|\[::1\])',
  );

  bool isStarting(String runnerId) => starting.value.contains(runnerId);

  void begin(String runnerId, {required bool isFlutter}) {
    isFlutter ? _flutter.add(runnerId) : _flutter.remove(runnerId);
    starting.value = {...starting.value, runnerId};
    _timers[runnerId]?.cancel();
    _timers[runnerId] = Timer(
      isFlutter ? flutterLimit : otherLimit,
      () => end(runnerId),
    );
  }

  void end(String runnerId) {
    _timers.remove(runnerId)?.cancel();
    _flutter.remove(runnerId);
    if (!starting.value.contains(runnerId)) return;
    starting.value = {
      for (final id in starting.value)
        if (id != runnerId) id,
    };
  }

  /// Ends the start when [log] shows its runner is ready.
  void onLog(ProcessLogEvent log) {
    final id = log.processId;
    if (!starting.value.contains(id)) return;
    final ready = _flutter.contains(id)
        ? log.line.startsWith('App started')
        : _localUrl.hasMatch(log.line);
    if (ready) end(id);
  }

  /// Ends the start when the runner is no longer running.
  void onStatus(String runnerId, ProcessStatus status) {
    if (status != ProcessStatus.running) end(runnerId);
  }

  void dispose() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
  }
}
