import 'dart:typed_data';

import 'package:connectivity/connectivity.dart';
import 'package:test/test.dart';

Future<(SecureRecordCodec, SecureRecordCodec)> codecs({
  int maxMessageBytes = SecureRecordCodec.defaultMaxMessageBytes,
  int? hostMaxMessageBytes,
}) async {
  final host = await NoiseKeyPair.generate();
  final i = await NoiseNkHandshake.initiator(
    remoteStatic: host.publicKey,
    prologue: const [],
  );
  final r = await NoiseNkHandshake.responder(
    localStatic: host,
    prologue: const [],
  );
  r.readMessage(i.writeMessage(const []));
  i.readMessage(r.writeMessage(const []));
  final a = i.split();
  final b = r.split();
  return (
    SecureRecordCodec(
      send: a.send,
      receive: a.receive,
      maxMessageBytes: maxMessageBytes,
    ),
    SecureRecordCodec(
      send: b.send,
      receive: b.receive,
      maxMessageBytes: hostMaxMessageBytes ?? maxMessageBytes,
    ),
  );
}

String? openAll(SecureRecordCodec codec, List<Uint8List> frames) {
  String? out;
  for (final f in frames) {
    out = codec.open(f);
  }
  return out;
}

void main() {
  test('a short message is one record and round-trips', () async {
    final (phone, host) = await codecs();
    final frames = phone.seal('{"method":"host.ping"}');
    expect(frames, hasLength(1));
    expect(frames.single[0], SecureRecordCodec.kindRecord);
    expect(host.open(frames.single), '{"method":"host.ping"}');
  });

  test('an empty message round-trips', () async {
    final (phone, host) = await codecs();
    expect(host.open(phone.seal('').single), '');
  });

  test('a large message spans full records and reassembles', () async {
    final (phone, host) = await codecs();
    final text = List.generate(300000, (i) => 'abcdé'[i % 5]).join();
    final frames = phone.seal(text);
    expect(frames.length, greaterThan(1));
    for (final f in frames.take(frames.length - 1)) {
      expect(host.open(f), isNull);
    }
    expect(host.open(frames.last), text);
    // The next message still works on the same counters.
    expect(host.open(phone.seal('next').single), 'next');
  });

  test('a message of exactly one full record is a single record', () async {
    final (phone, host) = await codecs();
    final text = 'x' * SecureRecordCodec.maxChunkData;
    final frames = phone.seal(text);
    expect(frames, hasLength(1));
    expect(host.open(frames.single), text);
  });

  test('a dropped record fails the rest of the message', () async {
    final (phone, host) = await codecs();
    final frames = phone.seal('y' * (SecureRecordCodec.maxChunkData * 2 + 5));
    expect(frames, hasLength(3));
    expect(host.open(frames[0]), isNull);
    expect(() => host.open(frames[2]), throwsA(isA<NoiseProtocolError>()));
  });

  test('a tampered record fails', () async {
    final (phone, host) = await codecs();
    final frame = phone.seal('hello').single;
    final tampered = Uint8List.fromList(frame)..[5] ^= 0x40;
    expect(() => host.open(tampered), throwsA(isA<NoiseProtocolError>()));
  });

  test('a replayed record fails', () async {
    final (phone, host) = await codecs();
    final frame = phone.seal('hello').single;
    expect(host.open(frame), 'hello');
    expect(() => host.open(frame), throwsA(isA<NoiseProtocolError>()));
  });

  test('a handshake frame after setup is rejected', () async {
    final (_, host) = await codecs();
    expect(
      () => host.open(SecureRecordCodec.frame(SecureRecordCodec.kindHello, [])),
      throwsA(isA<NoiseProtocolError>()),
    );
  });

  test('messages over the size limit are refused both ways', () async {
    final (phone, host) = await codecs(
      maxMessageBytes: SecureRecordCodec.maxChunkData + 10,
    );
    expect(
      () => phone.seal('z' * (SecureRecordCodec.maxChunkData + 11)),
      throwsA(isA<NoiseProtocolError>()),
    );

    // A sender with a larger limit cannot push past the receiver's limit.
    final (bigPhone, smallHost) = await codecs(
      maxMessageBytes: SecureRecordCodec.maxChunkData * 3,
      hostMaxMessageBytes: SecureRecordCodec.maxChunkData + 10,
    );
    final frames = bigPhone.seal('w' * (SecureRecordCodec.maxChunkData * 2));
    expect(smallHost.open(frames[0]), isNull);
    expect(() => smallHost.open(frames[1]), throwsA(isA<NoiseProtocolError>()));
  });

  test('a destroyed codec refuses to seal', () async {
    final (phone, _) = await codecs();
    phone.destroy();
    expect(() => phone.seal('late'), throwsA(isA<NoiseProtocolError>()));
  });
}
