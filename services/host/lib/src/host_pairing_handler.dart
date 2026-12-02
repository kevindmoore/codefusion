import 'package:connectivity/connectivity.dart';
import 'package:core/core.dart';
import 'package:persistence/persistence.dart';

class HostPairingHandler {
  HostPairingHandler({required this.db});

  final CodeFusionDatabase db;

  Future<Map<String, Object?>> createOffer(int port) async {
    final keyPair = await EncryptedChannel.generateIdentityKeyPair();
    final pubKey = await EncryptedChannel.extractPublicKeyBase64(keyPair);
    final offer = PairingOffer(
      serverId: 'codefusion-host',
      hostEndpoint: 'ws://127.0.0.1:$port',
      daemonPublicKeyB64: pubKey,
      expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 15)),
    );
    return {
      'offer': offer.toJson(),
      'offerUri': PairingCodec.encodeOfferFragment(offer),
    };
  }

  Future<Map<String, Object?>> pairDevice(
    String id,
    Map<String, Object?> payload,
  ) async {
    final device = PairedDevice(
      id: id,
      deviceName: (payload['deviceName'] as String?) ?? 'Mobile Client',
      publicKeyB64: payload['publicKeyB64'] as String,
      pairedAt: DateTime.now().toUtc(),
    );
    await db.upsertPairedDevice(device);
    return {'device': device.toJson()};
  }

  Future<Map<String, Object?>> listDevices() async {
    final devices = await db.listPairedDevices();
    return {'devices': devices.map((d) => d.toJson()).toList()};
  }

  Future<Map<String, Object?>> revokeDevice(String id) async {
    await db.revokePairedDevice(id);
    return {'revoked': true};
  }
}
