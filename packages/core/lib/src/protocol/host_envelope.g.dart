// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'host_envelope.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_HostEnvelope _$HostEnvelopeFromJson(Map<String, dynamic> json) =>
    _HostEnvelope(
      type: $enumDecode(_$HostEnvelopeTypeEnumMap, json['type']),
      method: json['method'] as String,
      requestId: json['requestId'] as String?,
      seq: (json['seq'] as num?)?.toInt(),
      payload:
          json['payload'] as Map<String, dynamic>? ?? const <String, Object?>{},
    );

Map<String, dynamic> _$HostEnvelopeToJson(_HostEnvelope instance) =>
    <String, dynamic>{
      'type': _$HostEnvelopeTypeEnumMap[instance.type]!,
      'method': instance.method,
      'requestId': instance.requestId,
      'seq': instance.seq,
      'payload': instance.payload,
    };

const _$HostEnvelopeTypeEnumMap = {
  HostEnvelopeType.request: 'request',
  HostEnvelopeType.response: 'response',
  HostEnvelopeType.event: 'event',
  HostEnvelopeType.error: 'error',
};
