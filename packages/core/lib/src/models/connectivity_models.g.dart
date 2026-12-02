// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'connectivity_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_PairingOffer _$PairingOfferFromJson(Map<String, dynamic> json) =>
    _PairingOffer(
      version: (json['version'] as num?)?.toInt() ?? 2,
      serverId: json['serverId'] as String,
      hostEndpoint: json['hostEndpoint'] as String,
      daemonPublicKeyB64: json['daemonPublicKeyB64'] as String,
      expiresAt: DateTime.parse(json['expiresAt'] as String),
    );

Map<String, dynamic> _$PairingOfferToJson(_PairingOffer instance) =>
    <String, dynamic>{
      'version': instance.version,
      'serverId': instance.serverId,
      'hostEndpoint': instance.hostEndpoint,
      'daemonPublicKeyB64': instance.daemonPublicKeyB64,
      'expiresAt': instance.expiresAt.toIso8601String(),
    };

_PairedDevice _$PairedDeviceFromJson(Map<String, dynamic> json) =>
    _PairedDevice(
      id: json['id'] as String,
      deviceName: json['deviceName'] as String,
      publicKeyB64: json['publicKeyB64'] as String,
      pairedAt: DateTime.parse(json['pairedAt'] as String),
      revokedAt: json['revokedAt'] == null
          ? null
          : DateTime.parse(json['revokedAt'] as String),
    );

Map<String, dynamic> _$PairedDeviceToJson(_PairedDevice instance) =>
    <String, dynamic>{
      'id': instance.id,
      'deviceName': instance.deviceName,
      'publicKeyB64': instance.publicKeyB64,
      'pairedAt': instance.pairedAt.toIso8601String(),
      'revokedAt': instance.revokedAt?.toIso8601String(),
    };
