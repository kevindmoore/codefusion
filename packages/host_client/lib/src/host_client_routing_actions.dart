import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

/// Result of sending one sample prompt to the router model.
typedef RouterTestResult = ({
  bool ok,
  String? error,
  String? kind,
  int? tier,
  String? reason,
  int? latencyMs,
});

/// Whether the Host can run Auto. [autoAvailable] is `null` when the Host
/// did not say (an older Host).
typedef RouterStatus = ({
  bool? autoAvailable,
  String? reason,
  String? backend,
  String? routerModel,
});

extension HostClientRoutingActions on HostClient {
  /// Whether Auto can run: the Claude router needs Claude Code installed,
  /// the local one a configured server.
  Future<RouterStatus> getRouterStatus() async {
    final res = await request(HostMethods.routerStatus);
    return (
      autoAvailable: res['autoAvailable'] as bool?,
      reason: res['reason'] as String?,
      backend: res['backend'] as String?,
      routerModel: res['routerModel'] as String?,
    );
  }

  Future<RouterEndpointConfig> getRouterConfig() async {
    final res = await request(HostMethods.routerGetConfig);
    return RouterEndpointConfig.fromJson(
      (res['config'] as Map).cast<String, Object?>(),
    );
  }

  Future<RouterEndpointConfig> saveRouterConfig(
    RouterEndpointConfig config,
  ) async {
    final res = await request(HostMethods.routerSaveConfig, {
      'config': config.toJson(),
    });
    return RouterEndpointConfig.fromJson(
      (res['config'] as Map).cast<String, Object?>(),
    );
  }

  /// Model ids the router server lists; [config] tests unsaved settings.
  Future<({List<String> models, String? error})> listRouterModels([
    RouterEndpointConfig? config,
  ]) async {
    final res = await request(HostMethods.routerListModels, {
      if (config != null) 'config': config.toJson(),
    });
    return (
      models: (res['models'] as List? ?? const []).cast<String>(),
      error: res['error'] as String?,
    );
  }

  /// OpenCode models the router's server can run, for Auto's local model.
  Future<({List<String> models, String? error})> listLocalModels([
    RouterEndpointConfig? config,
  ]) async {
    final res = await request(HostMethods.routerLocalModels, {
      if (config != null) 'config': config.toJson(),
    });
    return (
      models: (res['models'] as List? ?? const []).cast<String>(),
      error: res['error'] as String?,
    );
  }

  Future<RouterTestResult> testRouter([RouterEndpointConfig? config]) async {
    final res = await request(HostMethods.routerTest, {
      if (config != null) 'config': config.toJson(),
    });
    return (
      ok: res['ok'] == true,
      error: res['error'] as String?,
      kind: res['kind'] as String?,
      tier: res['tier'] as int?,
      reason: res['reason'] as String?,
      latencyMs: res['latencyMs'] as int?,
    );
  }
}
