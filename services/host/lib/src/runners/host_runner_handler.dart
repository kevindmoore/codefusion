import 'dart:io';

import 'package:codefusion_host/src/host_path_policy.dart';
import 'package:codefusion_host/src/module_registry.dart';
import 'package:codefusion_host/src/process_engine.dart';
import 'package:core/core.dart';
import 'package:persistence/persistence.dart';

/// Answers the runner and module requests: saved run configurations, starting
/// and stopping them, Flutter reloads, analyze/test tasks and device lists.
class HostRunnerHandler {
  HostRunnerHandler({
    required this.db,
    required this.processEngine,
    required this.moduleRegistry,
    this.pathPolicy,
  });

  final CodeFusionDatabase db;
  final ProcessEngine processEngine;
  final ModuleRegistry moduleRegistry;

  /// Confines a client-supplied working directory to registered projects,
  /// like every other client path. `null` skips the check (tests).
  final HostPathPolicy? pathPolicy;

  static const methods = {
    HostMethods.runnerList,
    HostMethods.runnerSave,
    HostMethods.runnerDelete,
    HostMethods.runnerStart,
    HostMethods.runnerStop,
    HostMethods.runnerExecuteAction,
    HostMethods.runnerStatuses,
    HostMethods.moduleList,
    HostMethods.flutterDevices,
  };

  Future<Map<String, Object?>> handle(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.runnerList:
        final runners = await db.listRunners(payload['projectId'] as String);
        return {'runners': runners.map((r) => r.toJson()).toList()};

      case HostMethods.runnerSave:
        final runner = _runner(payload)!;
        await db.upsertRunner(runner);
        return {'runner': runner.toJson()};

      case HostMethods.runnerDelete:
        final id = payload['runnerId'] as String;
        await processEngine.remove(id);
        await db.deleteRunner(id);
        return {'deleted': true};

      case HostMethods.runnerStart:
        final runner = await _withWorkingDirectory(_runner(payload)!);
        final handle = await processEngine.start(runner);
        return {'pid': handle.pid, 'status': handle.status.name};

      case HostMethods.runnerStop:
        await processEngine.stop(payload['runnerId'] as String);
        return {'stopped': true};

      case HostMethods.runnerExecuteAction:
        final id = payload['runnerId'] as String;
        final action = payload['action'] as String;
        final RunnerActionResult result;
        if (ProcessEngine.tasks.contains(action)) {
          // A task can run while the app is stopped, so the app sends the
          // runner's config; a running runner's own config is the fallback.
          final runner = _runner(payload) ?? processEngine.configOf(id);
          if (runner == null) {
            throw ArgumentError.value(id, 'runnerId', 'Unknown runner');
          }
          result = await processEngine.runTask(
            await _withWorkingDirectory(runner),
            action,
          );
        } else {
          result = await processEngine.executeAction(id, action);
        }
        return {'executed': result.ok, 'message': ?result.message};

      case HostMethods.runnerStatuses:
        return {
          'statuses': {
            for (final e in processEngine.statuses.entries) e.key: e.value.name,
          },
        };

      case HostMethods.moduleList:
        return {
          'modules': [for (final m in moduleRegistry.listModules()) m.toJson()],
        };

      case HostMethods.flutterDevices:
        final devices = await moduleRegistry.listFlutterDevices();
        return {
          'devices': [for (final d in devices) d.toJson()],
        };
    }
    throw ArgumentError.value(method, 'method', 'Not a runner method');
  }

  static RunnerConfig? _runner(Map<String, Object?> payload) {
    final raw = payload['runner'];
    if (raw is! Map) return null;
    return RunnerConfig.fromJson(raw.cast<String, Object?>());
  }

  /// A runner without a working directory runs in its project's root; one
  /// with a working directory must name a folder inside a registered
  /// project (a relative one is taken from the project root).
  Future<RunnerConfig> _withWorkingDirectory(RunnerConfig runner) async {
    final dir = runner.workingDirectory;
    final project = (await db.listProjects())
        .where((p) => p.id == runner.projectId)
        .firstOrNull;
    if (dir != null && dir.isNotEmpty) {
      final policy = pathPolicy;
      if (policy == null) return runner;
      return runner.copyWith(
        workingDirectory: await policy.requireAllowed(
          dir,
          relativeTo: project?.rootPath,
        ),
      );
    }
    if (project == null || !Directory(project.rootPath).existsSync()) {
      return runner;
    }
    return runner.copyWith(workingDirectory: project.rootPath);
  }
}
