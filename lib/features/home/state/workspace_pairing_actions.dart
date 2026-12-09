import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/host_endpoint_service.dart';

/// Pairing this device with a Host, and forgetting it again.
extension WorkspacePairingActions on WorkspaceStore {
  /// Saves how to reach the Host (from a scanned QR code or a typed address)
  /// and connects to it. Check [WorkspaceStore.isConnected] afterwards;
  /// [WorkspaceStore.connectionError] says why it failed.
  Future<void> pairWith({
    required Uri uri,
    String? token,
    String? hostKey,
    List<Uri> alternates = const [],
  }) async {
    final trimmed = token?.trim() ?? '';
    if (getIt.isRegistered<HostEndpointService>()) {
      final endpoints = getIt<HostEndpointService>();
      await endpoints.saveEndpoint(
        uri: uri,
        hostKey: hostKey,
        alternates: alternates,
      );
      await endpoints.saveAccessToken(trimmed);
    }
    client.accessToken = trimmed.isEmpty ? null : trimmed;
    hasAccessToken.value = client.accessToken != null;
    client.hostKey = hostKey;
    client.alternateUris = alternates;
    // Always reconnect so a changed token is presented to the Host.
    stopReconnecting();
    await client.disconnect();
    await client.setUri(uri);
    await connect();
  }

  /// Forgets the paired Host (address, token, Host key) and disconnects.
  /// A phone then shows the pairing screen; the desktop reconnects to the
  /// Host on this Mac.
  Future<void> unpair() async {
    if (getIt.isRegistered<HostEndpointService>()) {
      await getIt<HostEndpointService>().clearEndpoint();
    }
    stopReconnecting();
    await client.disconnect();
    client.accessToken = null;
    hasAccessToken.value = false;
    client.hostKey = null;
    client.alternateUris = const [];
    await client.setUri(Uri.parse(HostEndpointService.defaultUrl));
    isConnected.value = false;
    connectionError.value = null;
    hostUri.value = client.uri;
  }
}
