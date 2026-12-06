import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

extension HostClientUsageActions on HostClient {
  /// Each provider's account limits (Claude, Codex, Antigravity).
  Future<List<ProviderUsageReport>> providerUsage() async {
    final res = await request(HostMethods.providerUsage);
    return [
      for (final r in (res['reports'] as List?) ?? const [])
        if (r is Map) ProviderUsageReport.fromJson(r.cast<String, Object?>()),
    ];
  }
}
