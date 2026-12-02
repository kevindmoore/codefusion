import 'package:freezed_annotation/freezed_annotation.dart';

part 'connectivity_models.freezed.dart';
part 'connectivity_models.g.dart';

@freezed
abstract class PairingOffer with _$PairingOffer {
  const factory PairingOffer({
    @Default(2) int version,
    required String serverId,
    required String hostEndpoint,
    required String daemonPublicKeyB64,
    required DateTime expiresAt,
  }) = _PairingOffer;

  factory PairingOffer.fromJson(Map<String, Object?> json) =>
      _$PairingOfferFromJson(json);
}

@freezed
abstract class PairedDevice with _$PairedDevice {
  const factory PairedDevice({
    required String id,
    required String deviceName,
    required String publicKeyB64,
    required DateTime pairedAt,
    DateTime? revokedAt,
  }) = _PairedDevice;

  factory PairedDevice.fromJson(Map<String, Object?> json) =>
      _$PairedDeviceFromJson(json);
}
