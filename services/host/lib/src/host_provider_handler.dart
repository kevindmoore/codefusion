import 'package:codefusion_host/src/model_discovery_service.dart';
import 'package:codefusion_host/src/usage/provider_usage_service.dart';
import 'package:core/core.dart';
import 'package:providers/providers.dart';

/// Lists the AI providers and the models each one offers.
class HostProviderHandler {
  HostProviderHandler({
    required this.providerRegistry,
    required this.modelDiscovery,
    ProviderUsageService? usage,
  }) : usage = usage ?? ProviderUsageService();

  static const methods = {
    HostMethods.providerList,
    HostMethods.providerModels,
    HostMethods.providerUsage,
  };

  final ProviderRegistry providerRegistry;
  final ModelDiscoveryService modelDiscovery;
  final ProviderUsageService usage;

  Future<Map<String, Object?>> handle(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.providerList:
        return {
          'providers': providerRegistry
              .listCapabilities()
              .map((c) => c.toJson())
              .toList(),
        };
      case HostMethods.providerModels:
        final kind = ProviderKind.values.byName(
          (payload['provider'] as String?) ?? ProviderKind.claudeCode.name,
        );
        final models = await modelDiscovery.discoverModels(kind);
        return {
          'models': [
            for (final m in models)
              {'id': m.id, 'label': m.label, 'levels': m.levels},
          ],
        };
      case HostMethods.providerUsage:
        return {
          'reports': [for (final r in await usage.readAll()) r.toJson()],
        };
      default:
        throw UnsupportedError('Unknown method: $method');
    }
  }
}
