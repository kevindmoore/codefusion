import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

/// Development modules, Flutter devices and runners.
///
/// `listRunners` stays on [HostClient] itself so tests can override it.
extension HostClientRunnerActions on HostClient {
  Future<List<DevelopmentModuleDefinition>> listModules() async {
    final res = await request(HostMethods.moduleList);
    final items = (res['modules'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(DevelopmentModuleDefinition.fromJson).toList();
  }

  Future<List<TargetDeviceInfo>> listFlutterDevices() async {
    final res = await request(HostMethods.flutterDevices);
    final items = (res['devices'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(TargetDeviceInfo.fromJson).toList();
  }

  Future<RunnerConfig> saveRunner(RunnerConfig runner) async {
    final res = await request(HostMethods.runnerSave, {
      'runner': runner.toJson(),
    });
    return RunnerConfig.fromJson(
      (res['runner'] as Map).cast<String, Object?>(),
    );
  }

  Future<void> startRunner(RunnerConfig runner) async {
    await request(HostMethods.runnerStart, {'runner': runner.toJson()});
  }

  Future<void> stopRunner(String runnerId) async {
    await request(HostMethods.runnerStop, {'runnerId': runnerId});
  }

  /// Runs [action] on a runner. Tasks such as `analyze` need [runner] when the
  /// runner isn't running. Returns whether it worked and the Host's message.
  Future<({bool ok, String? message})> executeRunnerAction(
    String runnerId,
    String action, {
    RunnerConfig? runner,
  }) async {
    final res = await request(HostMethods.runnerExecuteAction, {
      'runnerId': runnerId,
      'action': action,
      if (runner != null) 'runner': runner.toJson(),
    });
    return (ok: res['executed'] == true, message: res['message'] as String?);
  }

  Future<void> deleteRunner(String runnerId) async {
    await request(HostMethods.runnerDelete, {'runnerId': runnerId});
  }

  /// Status of every runner and task the Host is tracking.
  Future<Map<String, ProcessStatus>> runnerStatuses() async {
    final res = await request(HostMethods.runnerStatuses);
    final raw = (res['statuses'] as Map? ?? const {}).cast<String, Object?>();
    final byName = ProcessStatus.values.asNameMap();
    return {
      for (final e in raw.entries)
        if (byName.containsKey(e.value)) e.key: byName[e.value]!,
    };
  }
}
