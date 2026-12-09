import 'dart:async';

import 'package:codefusion_host/src/log_redactor.dart';
import 'package:codefusion_host/src/process_engine.dart';
import 'package:codefusion_host/src/terminals/terminal_manager.dart';
import 'package:core/core.dart';

/// Turns runner and terminal activity into Host events for every client.
class HostEventForwarder {
  HostEventForwarder({
    required this.processEngine,
    required this.terminalManager,
    required this.emitEvent,
  });

  final ProcessEngine processEngine;
  final TerminalManager terminalManager;
  final void Function(
    String method,
    Map<String, Object?> payload, {
    bool resumable,
  })
  emitEvent;

  final _subscriptions = <StreamSubscription<Object?>>[];

  void start() {
    _subscriptions.addAll([
      processEngine.logs.listen((event) {
        final redacted = event.copyWith(line: LogRedactor.redact(event.line));
        emitEvent(HostMethods.eventRunnerLog, redacted.toJson());
      }),
      processEngine.statusChanges.listen((entry) {
        emitEvent(HostMethods.eventRunnerStatus, {
          'runnerId': entry.$1,
          'status': entry.$2.name,
        });
      }),
      // Terminal output is not replayed by `events.resume`: it would crowd
      // out other events, and a reconnecting app redraws from
      // `terminal.list`.
      terminalManager.output.listen((entry) {
        emitEvent(HostMethods.eventTerminalOutput, {
          'terminalId': entry.$1,
          'data': entry.$2,
        }, resumable: false);
      }),
      terminalManager.exits.listen((entry) {
        emitEvent(HostMethods.eventTerminalExit, {
          'terminalId': entry.$1,
          'exitCode': entry.$2,
        });
      }),
    ]);
  }

  Future<void> cancel() async {
    for (final s in _subscriptions) {
      await s.cancel();
    }
    _subscriptions.clear();
  }
}
