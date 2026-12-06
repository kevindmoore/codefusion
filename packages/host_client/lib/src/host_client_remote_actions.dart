import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

/// Phone access settings on the Host: same-network listening and the relay.
extension HostClientRemoteActions on HostClient {
  Future<RemoteAccessInfo> remoteAccessInfo() async =>
      RemoteAccessInfo.fromJson(await request(HostMethods.remoteGetInfo));

  /// Changes only the settings passed. An empty [relayUrl] turns the relay
  /// off.
  Future<RemoteAccessInfo> configureRemoteAccess({
    bool? lanEnabled,
    int? lanPort,
    String? relayUrl,
    bool? tunnelEnabled,
  }) async => RemoteAccessInfo.fromJson(
    await request(HostMethods.remoteConfigure, {
      'lanEnabled': ?lanEnabled,
      'lanPort': ?lanPort,
      'relayUrl': ?relayUrl,
      'tunnelEnabled': ?tunnelEnabled,
    }),
  );
}
