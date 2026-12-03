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
    runnerStatuses.value = {
      ...runnerStatuses.value,
      effective.id: ProcessStatus.running,
    };
    if (client.isConnected) {
      await client.startRunner(effective);
    }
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

  Future<void> executeRunnerAction(String runnerId, String action) async {
    if (client.isConnected) {
      await client.executeRunnerAction(runnerId, action);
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
