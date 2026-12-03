import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

extension HostClientPairingActions on HostClient {
  Future<({PairingOffer offer, String offerUri})> createPairingOffer() async {
    final res = await request(HostMethods.pairingCreateOffer);
    return (
      offer: PairingOffer.fromJson(
        (res['offer'] as Map).cast<String, Object?>(),
      ),
      offerUri: res['offerUri'] as String? ?? '',
    );
  }

  Future<PairedDevice> pairDevice({
    required String deviceName,
    required String publicKeyB64,
  }) async {
    final res = await request(HostMethods.pairingPairDevice, {
      'deviceName': deviceName,
      'publicKeyB64': publicKeyB64,
    });
    return PairedDevice.fromJson(
      (res['device'] as Map).cast<String, Object?>(),
    );
  }

  Future<List<PairedDevice>> listPairedDevices() async {
    final res = await request(HostMethods.pairingListDevices);
    final items = (res['devices'] as List? ?? const [])
        .cast<Map<String, Object?>>();
    return items.map(PairedDevice.fromJson).toList();
  }

  Future<void> revokePairedDevice(String id) =>
      request(HostMethods.pairingRevokeDevice, {'id': id});
}
