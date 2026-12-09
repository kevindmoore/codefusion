import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:host_client/host_client.dart';

/// Lets a paired phone follow its Host's free tunnel to a new address.
///
/// The tunnel's name changes whenever it restarts. When none of the saved
/// addresses answer, the client looks up the Host's latest sealed post (see
/// [TunnelAddressFinder]); an address that works replaces the old tunnel
/// address in the saved list, so the next connection goes straight there.
class TunnelRediscovery {
  const TunnelRediscovery._();

  /// Quick-tunnel addresses all end with this; the old one is dropped when
  /// a new one is found.
  static const tunnelSuffix = '.trycloudflare.com';

  static void attach(
    HostClient client,
    HostEndpointService endpoints, {
    TunnelAddressFinder Function(String accessToken)? finder,
    void Function(bool searching)? onSearching,
  }) {
    final makeFinder =
        finder ?? (token) => TunnelAddressFinder(accessToken: token);
    client.discoverUri = () async {
      final token = client.accessToken?.trim();
      if (token == null || token.isEmpty) return null;
      // Tells the app so it can say why reconnecting takes a while.
      onSearching?.call(true);
      try {
        return await makeFinder(token).find();
      } finally {
        onSearching?.call(false);
      }
    };
    client.onDiscovered = (found) {
      final next = withTunnel(client.alternateUris, found);
      client.alternateUris = next;
      endpoints.saveAlternateUris(next);
    };
  }

  /// [alternates] with any old tunnel address replaced by [found].
  static List<Uri> withTunnel(List<Uri> alternates, Uri found) => [
    for (final a in alternates)
      if (!a.host.endsWith(tunnelSuffix) && a != found) a,
    found,
  ];
}
