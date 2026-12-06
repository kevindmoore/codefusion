import 'package:codefusion_host/src/remote/host_identity.dart';
import 'package:connectivity/connectivity.dart';
import 'package:core/core.dart';
import 'package:persistence/persistence.dart';

/// Pairing offers and the paired-device list.
class HostPairingHandler {
  HostPairingHandler({
    required this.db,
    required this.identity,
    required this.port,
    required this.nextId,
  });

  static const methods = {
    HostMethods.pairingCreateOffer,
    HostMethods.pairingPairDevice,
    HostMethods.pairingListDevices,
    HostMethods.pairingRevokeDevice,
  };

  final CodeFusionDatabase db;
  final HostIdentity identity;

  /// The Host's loopback port, for the offer's local endpoint.
  final int port;
  final String Function(String prefix) nextId;

  Future<Map<String, Object?>> handle(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.pairingCreateOffer:
        return createOffer();
      case HostMethods.pairingPairDevice:
        return pairDevice(nextId('dev'), payload);
      case HostMethods.pairingListDevices:
        return listDevices();
      case HostMethods.pairingRevokeDevice:
        return revokeDevice(payload['id'] as String);
      default:
        throw UnsupportedError('Unknown method: $method');
    }
  }

  Future<Map<String, Object?>> createOffer() async {
    final offer = PairingOffer(
      serverId: identity.hostId,
      hostEndpoint: 'ws://127.0.0.1:$port',
      daemonPublicKeyB64: identity.publicKeyB64,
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
