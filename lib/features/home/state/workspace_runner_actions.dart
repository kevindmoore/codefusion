import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

extension WorkspaceRunnerAndMemoryActions on WorkspaceStore {
  Future<void> saveRunner(RunnerConfig runner) async {
    final saved = client.isConnected ? await client.saveRunner(runner) : runner;
    final list =
        runnersByProject.value[saved.projectId] ?? const <RunnerConfig>[];
    final idx = list.indexWhere((r) => r.id == saved.id);
    runnersByProject.value = {
      ...runnersByProject.value,
      saved.projectId: idx >= 0
          ? [
              for (var i = 0; i < list.length; i++)
                if (i == idx) saved else list[i],
            ]
          : [...list, saved],
    };
  }

  Future<void> startRunner(RunnerConfig runner) async {
    final effective =
        (runner.workingDirectory == null || runner.workingDirectory!.isEmpty)
        ? runner.copyWith(workingDirectory: selectedProject.value?.rootPath)
        : runner;
    // A second click while starting does nothing.
    if (runnerStart.isStarting(effective.id)) return;
    _setRunnerStatus(effective.id, ProcessStatus.running);
    if (!client.isConnected) return;
    runnerStart.begin(effective.id, isFlutter: effective.moduleId == 'flutter');
    try {
      await client.startRunner(effective);
    } catch (_) {
      // The Host logs the reason in the runner's output.
      runnerStart.end(effective.id);
      _setRunnerStatus(effective.id, ProcessStatus.failed);
    }
  }

  /// Stops the runner if it's running and removes its saved configuration.
  Future<void> deleteRunner(RunnerConfig runner) async {
    if (client.isConnected) await client.deleteRunner(runner.id);
    final list = runnersByProject.value[runner.projectId] ?? const [];
    runnersByProject.value = {
      ...runnersByProject.value,
      runner.projectId: [
        for (final r in list)
          if (r.id != runner.id) r,
      ],
    };
    runnerStatuses.value = {
      for (final e in runnerStatuses.value.entries)
        if (e.key != runner.id && !e.key.startsWith('${runner.id}:'))
          e.key: e.value,
    };
    runnerLogs.value = [
      for (final l in runnerLogs.value)
        if (l.processId != runner.id &&
            !l.processId.startsWith('${runner.id}:'))
          l,
    ];
    if (logRunnerId.value == runner.id) logRunnerId.value = null;
  }

  /// Removes the output of [runnerId] (and its tasks) from the logs.
  void clearRunnerLogs(String runnerId) {
    runnerLogs.value = [
      for (final l in runnerLogs.value)
        if (l.processId != runnerId && !l.processId.startsWith('$runnerId:')) l,
    ];
  }

  /// Picks up runners still running on the Host, e.g. after reconnecting.
  Future<void> refreshRunnerStatuses() async {
    if (!client.isConnected) return;
    runnerStatuses.value = {
      ...runnerStatuses.value,
      ...await client.runnerStatuses(),
    };
  }

  /// Applies a runner log or status event; false for any other event.
  bool applyRunnerEvent(HostEnvelope env) {
    if (env.method == HostMethods.eventRunnerLog) {
      final log = ProcessLogEvent.fromJson(env.payload);
      // Keep the newest lines only; a long `flutter run` prints a lot.
      final logs = runnerLogs.value;
      final max = WorkspaceStore.maxRunnerLogLines;
      final kept = logs.length >= max
          ? logs.sublist(logs.length - max + 1)
          : logs;
      runnerLogs.value = [...kept, log];
      runnerStart.onLog(log);
      return true;
    }
    if (env.method == HostMethods.eventRunnerStatus) {
      final runnerId = env.payload['runnerId'] as String?;
      final status = ProcessStatus.values.asNameMap()[env.payload['status']];
      if (runnerId != null && status != null) {
        _setRunnerStatus(runnerId, status);
      }
      return true;
    }
    return false;
  }

  void _setRunnerStatus(String id, ProcessStatus status) {
    // A new run starts with a clean log, so the previous run's errors don't
    // keep showing on the tile and in the logs panel.
    if (status == ProcessStatus.running &&
        runnerStatuses.value[id] != ProcessStatus.running) {
      runnerLogs.value = [
        for (final l in runnerLogs.value)
          if (l.processId != id) l,
      ];
      // Show the run that just started (tasks like `r1:analyze` belong to r1).
      logRunnerId.value = id.split(':').first;
    }
    runnerStatuses.value = {...runnerStatuses.value, id: status};
    runnerStart.onStatus(id, status);
  }

  Future<void> stopRunner(String runnerId) async {
    runnerStatuses.value = {
      ...runnerStatuses.value,
      runnerId: ProcessStatus.cancelled,
    };
    if (client.isConnected) {
      await client.stopRunner(runnerId);
    }
  }

  /// Runs [action] (hot reload, analyze, …) and returns the Host's message
  /// when it didn't work, so the caller can show it.
  Future<String?> executeRunnerAction(
    RunnerConfig runner,
    String action,
  ) async {
    if (!client.isConnected) return 'Not connected to the Host.';
    try {
      final result = await client.executeRunnerAction(
        runner.id,
        action,
        runner: runner,
      );
      return result.ok ? null : (result.message ?? '$action did not run.');
    } catch (e) {
      return '$action failed: $e';
    }
  }

  Future<void> refreshFlutterDevices() async {
    if (!client.isConnected) return;
    flutterDevices.value = await client.listFlutterDevices();
  }

  Future<void> saveMemoryEntry(MemoryEntry entry) async {
    final saved = client.isConnected ? await client.saveMemory(entry) : entry;
    final list = memoryEntries.value;
    final idx = list.indexWhere((e) => e.id == saved.id);
    memoryEntries.value = idx >= 0
        ? [
            for (var i = 0; i < list.length; i++)
              if (i == idx) saved else list[i],
          ]
        : [saved, ...list];
  }

  Future<void> deleteMemoryEntry(String id) async {
    memoryEntries.value = memoryEntries.value.where((e) => e.id != id).toList();
    if (client.isConnected) {
      await client.deleteMemory(id);
    }
  }

  Future<void> configureIntelligence({
    required bool enabled,
    required IntelligenceMode mode,
  }) async {
    if (client.isConnected) {
      intelligenceStatus.value = await client.configureIntelligence(
        enabled: enabled,
        mode: mode,
      );
    } else if (intelligenceStatus.value != null) {
      intelligenceStatus.value = intelligenceStatus.value!.copyWith(
        isEnabled: enabled,
        mode: mode,
      );
    }
  }
}
