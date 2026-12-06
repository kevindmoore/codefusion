import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:connectivity/connectivity.dart';
import 'package:test/test.dart';

String hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Uint8List fromHex(String text) => Uint8List.fromList([
  for (var i = 0; i < text.length; i += 2)
    int.parse(text.substring(i, i + 2), radix: 16),
]);

Future<({CipherState send, CipherState receive, NoiseNkHandshake hs})> _side(
  NoiseNkHandshake hs,
) async {
  final keys = hs.split();
  return (send: keys.send, receive: keys.receive, hs: hs);
}

void main() {
  // Third-party vectors (cacophony and noise-c), vendored by Paseo.
  final vectors =
      (jsonDecode(
            File('test/fixtures/nk-25519-chachapoly-sha256.json')
                .readAsStringSync(),
          ) as Map)['vectors']
          as List;

  group(NoiseNkHandshake.protocolName, () {
    for (final v in vectors.cast<Map<String, Object?>>()) {
      test('matches vector from ${v['source']}', () async {
        expect(v['name'], NoiseNkHandshake.protocolName);
        final respStatic = await NoiseKeyPair.fromSecretKey(
          fromHex(v['resp_static'] as String),
        );
        expect(hex(respStatic.publicKey), v['init_remote_static']);

        final initiator = await NoiseNkHandshake.initiator(
          remoteStatic: fromHex(v['init_remote_static'] as String),
          prologue: fromHex(v['init_prologue'] as String),
          ephemeral: await NoiseKeyPair.fromSecretKey(
            fromHex(v['init_ephemeral'] as String),
          ),
        );
        final responder = await NoiseNkHandshake.responder(
          localStatic: respStatic,
          prologue: fromHex(v['resp_prologue'] as String),
          ephemeral: await NoiseKeyPair.fromSecretKey(
            fromHex(v['resp_ephemeral'] as String),
          ),
        );

        final messages = (v['messages'] as List).cast<Map<String, Object?>>();
        final m1 = messages[0];
        final m2 = messages[1];
        final msg1 = initiator.writeMessage(fromHex(m1['payload'] as String));
        expect(hex(msg1), m1['ciphertext']);
        expect(hex(responder.readMessage(msg1)), m1['payload']);
        final msg2 = responder.writeMessage(fromHex(m2['payload'] as String));
        expect(hex(msg2), m2['ciphertext']);
        expect(hex(initiator.readMessage(msg2)), m2['payload']);
        expect(initiator.isComplete, isTrue);
        expect(responder.isComplete, isTrue);
        expect(hex(initiator.handshakeHash), hex(responder.handshakeHash));
        if (v['handshake_hash'] != null) {
          expect(hex(initiator.handshakeHash), v['handshake_hash']);
        }

        final client = await _side(initiator);
        final server = await _side(responder);
        final transport = messages.sublist(2);
        for (var i = 0; i < transport.length; i++) {
          final fromInitiator = i.isEven;
          final sender = fromInitiator ? client.send : server.send;
          final receiver = fromInitiator ? server.receive : client.receive;
          final payload = fromHex(transport[i]['payload'] as String);
          final ct = sender.encryptWithAd(const [], payload);
          expect(hex(ct), transport[i]['ciphertext']);
          expect(hex(receiver.decryptWithAd(const [], ct)), hex(payload));
        }
      });
    }
  });

  Future<
    ({
      ({CipherState send, CipherState receive}) client,
      ({CipherState send, CipherState receive}) server,
    })
  >
  session() async {
    final host = await NoiseKeyPair.generate();
    final prologue = utf8.encode('test');
    final i = await NoiseNkHandshake.initiator(
      remoteStatic: host.publicKey,
      prologue: prologue,
    );
    final r = await NoiseNkHandshake.responder(
      localStatic: host,
      prologue: prologue,
    );
    r.readMessage(i.writeMessage(const []));
    i.readMessage(r.writeMessage(const []));
    return (client: i.split(), server: r.split());
  }

  test('rejects replayed, reflected and out-of-order records', () async {
    final s = await session();
    final first = s.client.send.encryptWithAd(const [], [1]);
    final second = s.client.send.encryptWithAd(const [], [2]);
    expect(s.server.receive.decryptWithAd(const [], first), [1]);
    // A duplicate fails, and the failure does not advance the counter.
    expect(
      () => s.server.receive.decryptWithAd(const [], first),
      throwsA(isA<NoiseProtocolError>()),
    );
    expect(s.server.receive.decryptWithAd(const [], second), [2]);
    // A record handed back to its own sender fails.
    expect(
      () => s.client.receive.decryptWithAd(const [], second),
      throwsA(isA<NoiseProtocolError>()),
    );
    final third = s.client.send.encryptWithAd(const [], [3]);
    final fourth = s.client.send.encryptWithAd(const [], [4]);
    expect(
      () => s.server.receive.decryptWithAd(const [], fourth),
      throwsA(isA<NoiseProtocolError>()),
    );
    expect(s.server.receive.decryptWithAd(const [], third), [3]);
    expect(s.server.receive.decryptWithAd(const [], fourth), [4]);
  });

  test('both directions use different keys from the first message', () async {
    final s = await session();
    final up = s.client.send.encryptWithAd(const [], [9, 9, 9]);
    final down = s.server.send.encryptWithAd(const [], [9, 9, 9]);
    expect(hex(up), isNot(hex(down)));
  });

  test('a recorded first message cannot open a fresh session', () async {
    final host = await NoiseKeyPair.generate();
    final prologue = utf8.encode('test');
    final i = await NoiseNkHandshake.initiator(
      remoteStatic: host.publicKey,
      prologue: prologue,
    );
    final msg1 = i.writeMessage(const []);
    final original = await NoiseNkHandshake.responder(
      localStatic: host,
      prologue: prologue,
    );
    original.readMessage(msg1);
    i.readMessage(original.writeMessage(const []));
    final record = i.split().send.encryptWithAd(const [], [7]);

    final replayTarget = await NoiseNkHandshake.responder(
      localStatic: host,
      prologue: prologue,
    );
    replayTarget.readMessage(msg1);
    replayTarget.writeMessage(const []);
    expect(
      () => replayTarget.split().receive.decryptWithAd(const [], record),
      throwsA(isA<NoiseProtocolError>()),
    );
  });

  test('rejects a low-order ephemeral and a wrong Host key', () async {
    final host = await NoiseKeyPair.generate();
    final prologue = utf8.encode('test');
    final responder = await NoiseNkHandshake.responder(
      localStatic: host,
      prologue: prologue,
    );
    expect(
      () => responder.readMessage(Uint8List(32 + 16)),
      throwsA(isA<NoiseProtocolError>()),
    );

    final other = await NoiseKeyPair.generate();
    final initiator = await NoiseNkHandshake.initiator(
      remoteStatic: other.publicKey,
      prologue: prologue,
    );
    final victim = await NoiseNkHandshake.responder(
      localStatic: host,
      prologue: prologue,
    );
    expect(
      () => victim.readMessage(initiator.writeMessage(const [])),
      throwsA(isA<NoiseProtocolError>()),
    );
  });

  test('a different prologue fails the handshake', () async {
    final host = await NoiseKeyPair.generate();
    final i = await NoiseNkHandshake.initiator(
      remoteStatic: host.publicKey,
      prologue: utf8.encode('a'),
    );
    final r = await NoiseNkHandshake.responder(
      localStatic: host,
      prologue: utf8.encode('b'),
    );
    expect(
      () => r.readMessage(i.writeMessage(const [])),
      throwsA(isA<NoiseProtocolError>()),
    );
  });

  test('stops at the nonce limit and keeps state on a failed tag', () {
    final key = Uint8List.fromList(List.generate(32, (i) => i + 1));
    final sender = CipherState()
      ..initializeKey(Uint8List.fromList(key), nonce: 0x1FFFFFFFFFFFFE);
    final receiver = CipherState()
      ..initializeKey(Uint8List.fromList(key), nonce: 0x1FFFFFFFFFFFFE);
    final last = sender.encryptWithAd(const [], [1, 2, 3]);
    expect(
      () => sender.encryptWithAd(const [], [4]),
      throwsA(isA<NoiseProtocolError>()),
    );
    final tampered = Uint8List.fromList(last)..[0] ^= 1;
    expect(
      () => receiver.decryptWithAd(const [], tampered),
      throwsA(isA<NoiseProtocolError>()),
    );
    expect(receiver.decryptWithAd(const [], last), [1, 2, 3]);
    expect(
      () => receiver.decryptWithAd(const [], last),
      throwsA(isA<NoiseProtocolError>()),
    );
  });

  test('a destroyed cipher state refuses to send in clear', () async {
    final s = await session();
    s.client.send.destroy();
    expect(
      () => s.client.send.encryptWithAd(const [], [1]),
      throwsA(isA<NoiseProtocolError>()),
    );
  });

  test('refuses to proceed out of turn or after completion', () async {
    final host = await NoiseKeyPair.generate();
    final i = await NoiseNkHandshake.initiator(
      remoteStatic: host.publicKey,
      prologue: const [],
    );
    final r = await NoiseNkHandshake.responder(
      localStatic: host,
      prologue: const [],
    );
    expect(() => r.writeMessage(const []), throwsA(isA<NoiseProtocolError>()));
    expect(i.split, throwsA(isA<NoiseProtocolError>()));
    r.readMessage(i.writeMessage(const []));
    expect(() => i.writeMessage(const []), throwsA(isA<NoiseProtocolError>()));
    i.readMessage(r.writeMessage(const []));
    expect(() => i.readMessage(const []), throwsA(isA<NoiseProtocolError>()));
    i.split();
    expect(i.split, throwsA(isA<NoiseProtocolError>()));
  });
}
