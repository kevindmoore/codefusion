import 'dart:async';
import 'dart:convert';

import 'package:codefusion_relay/codefusion_relay.dart';
import 'package:connectivity/connectivity.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'relay_harness.dart';

/// A real Noise session from a phone to a Host through the relay: the relay
/// only ever sees ciphertext, and both ends read each other's messages.
void main() {
  late RelayServer relay;

  setUp(() async {
    relay = RelayServer();
    await relay.start(port: 0);
  });
  tearDown(() => relay.stop());

  test('a Noise session runs end to end through the relay', () async {
    final id = newHostId();
    final hostKey = await NoiseKeyPair.generate();

    // Host side: a control socket, and on each notice a data socket that
    // answers the handshake with the Host's static key.
    final control = WebSocketChannel.connect(relayUri(relay, 'v1/host?id=$id'));
    await control.ready;
    final hostChannel = Completer<SecureWebSocketChannel>();
    control.stream.listen((raw) async {
      final sid =
          (jsonDecode(raw as String) as Map<String, Object?>)['sid'] as String;
      final data = WebSocketChannel.connect(
        relayUri(relay, 'v1/host/session?id=$id&sid=$sid'),
      );
      await data.ready;
      hostChannel.complete(
        await SecureWebSocketChannel.accept(data, hostKey: hostKey),
      );
    });

    // Phone side: trusts only the Host's public key.
    final phone = await SecureWebSocketChannel.initiate(
      WebSocketChannel.connect(relayUri(relay, 'v1/client?id=$id')),
      hostPublicKey: hostKey.publicKey,
    );
    final host = await hostChannel.future.timeout(const Duration(seconds: 5));
    expect(phone.handshakeHash, host.handshakeHash);

    final atHost = StreamIterator<dynamic>(host.stream);
    final atPhone = StreamIterator<dynamic>(phone.stream);

    phone.sink.add('{"method":"host.authenticate"}');
    expect(await atHost.moveNext(), isTrue);
    expect(atHost.current, '{"method":"host.authenticate"}');

    host.sink.add('{"type":"response"}');
    expect(await atPhone.moveNext(), isTrue);
    expect(atPhone.current, '{"type":"response"}');

    // Larger than one Noise message, so it crosses the relay as several
    // records.
    final big = List.generate(200 * 1024, (i) => 'abcdefghij'[i % 10]).join();
    host.sink.add(big);
    expect(await atPhone.moveNext(), isTrue);
    expect(atPhone.current, big);
    phone.sink.add(big);
    expect(await atHost.moveNext(), isTrue);
    expect(atHost.current, big);

    await phone.sink.close(1000);
    expect(await atHost.moveNext(), isFalse);
    await control.sink.close();
    await eventually(() => relay.sessionCount == 0 && relay.hostCount == 0);
  });

  test('a phone pinned to a different key fails the handshake', () async {
    final id = newHostId();
    final hostKey = await NoiseKeyPair.generate();
    final impostorTarget = await NoiseKeyPair.generate();

    final control = WebSocketChannel.connect(relayUri(relay, 'v1/host?id=$id'));
    await control.ready;
    final hostResult = Completer<Object>();
    control.stream.listen((raw) async {
      final sid =
          (jsonDecode(raw as String) as Map<String, Object?>)['sid'] as String;
      final data = WebSocketChannel.connect(
        relayUri(relay, 'v1/host/session?id=$id&sid=$sid'),
      );
      try {
        await SecureWebSocketChannel.accept(data, hostKey: hostKey);
        hostResult.complete('accepted');
      } catch (e) {
        hostResult.complete(e);
      }
    });

    await expectLater(
      SecureWebSocketChannel.initiate(
        WebSocketChannel.connect(relayUri(relay, 'v1/client?id=$id')),
        hostPublicKey: impostorTarget.publicKey,
      ),
      throwsA(anything),
    );
    expect(await hostResult.future, isA<NoiseProtocolError>());
    await control.sink.close();
  });
}
