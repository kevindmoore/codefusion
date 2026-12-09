import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:codefusion_relay/codefusion_relay.dart';
import 'package:connectivity/connectivity.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'relay_harness.dart';

void main() {
  late RelayServer relay;

  Future<RelayServer> startRelay(RelayServer server) async {
    await server.start(port: 0);
    return server;
  }

  setUp(() async => relay = await startRelay(RelayServer()));
  tearDown(() => relay.stop());

  test('health answers ok', () async {
    final client = HttpClient();
    addTearDown(client.close);
    final request = await client.getUrl(
      Uri.parse('http://127.0.0.1:${relay.port}/health'),
    );
    final response = await request.close();
    expect(response.statusCode, 200);
    final body = await response.transform(utf8.decoder).join();
    expect(jsonDecode(body), {'status': 'ok'});
  });

  test('a phone for an offline Host is closed with 4404', () async {
    final phone = await connectPhone(relay, await newHostId());
    expect(await phone.closed(), RelayCloseCodes.hostOffline);
  });

  test(
    'forwards a session both ways, flushing early frames in order',
    () async {
      final id = await newHostId();
      final control = await connectControl(relay, id);
      final phone = await connectPhone(relay, id);
      phone.send('early-1');
      phone.send(Uint8List.fromList([1, 2, 3]));
      phone.send('early-2');

      final sid = await nextSessionId(control);
      final data = await connectData(relay, id, sid);
      expect(await data.next(), 'early-1');
      final binary = await data.next();
      expect(binary, isA<List<int>>());
      expect(binary, [1, 2, 3]);
      expect(await data.next(), 'early-2');

      phone.send('after');
      expect(await data.next(), 'after');
      data.send('reply');
      data.send(Uint8List.fromList([9, 8]));
      expect(await phone.next(), 'reply');
      final back = await phone.next();
      expect(back, isA<List<int>>());
      expect(back, [9, 8]);

      await phone.close(1000);
      expect(await data.closed(), 1000);
      await eventually(() => relay.sessionCount == 0);
      await control.close();
      await eventually(() => relay.hostCount == 0);
    },
  );

  test('a newer control socket replaces the old one with 4409 and hears '
      'about waiting sessions', () async {
    final id = await newHostId();
    final first = await connectControl(relay, id);
    final phone = await connectPhone(relay, id);
    final announced = await nextSessionId(first);

    final second = await connectControl(relay, id);
    expect(await first.closed(), RelayCloseCodes.replaced);
    expect(await nextSessionId(second), announced);

    final data = await connectData(relay, id, announced);
    phone.send('hi');
    expect(await data.next(), 'hi');

    final phone2 = await connectPhone(relay, id);
    final sid2 = await nextSessionId(second);
    expect(sid2, isNot(announced));
    await phone2.close();
    expect(relay.hostCount, 1);
  });

  test('a session the Host never attaches is closed with 4504', () async {
    await relay.stop();
    relay = await startRelay(
      RelayServer(attachTimeout: const Duration(milliseconds: 200)),
    );
    final id = await newHostId();
    final control = await connectControl(relay, id);
    final phone = await connectPhone(relay, id);
    await nextSessionId(control);
    expect(await phone.closed(), RelayCloseCodes.attachTimeout);
    await eventually(() => relay.sessionCount == 0);
  });

  test('too many frames before the Host attaches closes with 4413', () async {
    await relay.stop();
    relay = await startRelay(RelayServer(maxPendingFrames: 3));
    final id = await newHostId();
    await connectControl(relay, id);
    final phone = await connectPhone(relay, id);
    for (var i = 0; i < 5; i++) {
      phone.send('frame $i');
    }
    expect(await phone.closed(), RelayCloseCodes.tooLarge);
    await eventually(() => relay.sessionCount == 0);
  });

  test('too many bytes before the Host attaches closes with 4413', () async {
    await relay.stop();
    relay = await startRelay(RelayServer(maxPendingBytes: 1000));
    final id = await newHostId();
    await connectControl(relay, id);
    final phone = await connectPhone(relay, id);
    phone.send(Uint8List(600));
    phone.send(Uint8List(600));
    expect(await phone.closed(), RelayCloseCodes.tooLarge);
  });

  test('a frame over the limit closes both sides with 4413', () async {
    await relay.stop();
    relay = await startRelay(RelayServer(maxFrameBytes: 1000));
    final id = await newHostId();
    final control = await connectControl(relay, id);
    final phone = await connectPhone(relay, id);
    final data = await connectData(relay, id, await nextSessionId(control));
    phone.send(Uint8List(500));
    expect(await data.next(), hasLength(500));
    phone.send(Uint8List(2000));
    expect(await phone.closed(), RelayCloseCodes.tooLarge);
    expect(await data.closed(), RelayCloseCodes.tooLarge);
  });

  test('an oversized text frame from the Host is refused too', () async {
    await relay.stop();
    relay = await startRelay(RelayServer(maxFrameBytes: 1000));
    final id = await newHostId();
    final control = await connectControl(relay, id);
    final phone = await connectPhone(relay, id);
    final data = await connectData(relay, id, await nextSessionId(control));
    // 400 code units but 1200 UTF-8 bytes.
    data.send('€' * 400);
    expect(await data.closed(), RelayCloseCodes.tooLarge);
    expect(await phone.closed(), RelayCloseCodes.tooLarge);
  });

  test('a Host over its session limit gets 4429 for the extra phone', () async {
    await relay.stop();
    relay = await startRelay(RelayServer(maxSessionsPerHost: 2));
    final id = await newHostId();
    final control = await connectControl(relay, id);
    await connectPhone(relay, id);
    await connectPhone(relay, id);
    await nextSessionId(control);
    await nextSessionId(control);
    final third = await connectPhone(relay, id);
    expect(await third.closed(), RelayCloseCodes.tooMany);
  });

  test('a relay over its Host limit refuses a new Host with 4429', () async {
    await relay.stop();
    relay = await startRelay(RelayServer(maxHosts: 1));
    final id = await newHostId();
    await connectControl(relay, id);
    final other = await connectControl(relay, await newHostId());
    expect(await other.closed(), RelayCloseCodes.tooMany);
    // The same Host reconnecting is a replacement, not a new Host.
    final again = await connectControl(relay, id);
    final phone = await connectPhone(relay, id);
    await nextSessionId(again);
    await phone.close();
  });

  test('the Host closing its data socket closes the phone', () async {
    final id = await newHostId();
    final control = await connectControl(relay, id);
    final phone = await connectPhone(relay, id);
    final data = await connectData(relay, id, await nextSessionId(control));
    await data.close(4000, 'done');
    expect(await phone.closed(), 4000);
    expect(phone.channel.closeReason, 'done');
    await eventually(() => relay.sessionCount == 0);
  });

  test('a close without a status reaches the peer as 1000', () async {
    final id = await newHostId();
    final control = await connectControl(relay, id);
    final phone = await connectPhone(relay, id);
    final data = await connectData(relay, id, await nextSessionId(control));
    await phone.close();
    expect(await data.closed(), RelayCloseCodes.normal);
    await eventually(() => relay.sessionCount == 0);
  });

  test('a phone that drops without a close frame closes the Host side '
      'with 1000', () async {
    final id = await newHostId();
    final control = await connectControl(relay, id);
    final phone = await rawUpgrade(relay, 'v1/client?id=$id');
    final data = await connectData(relay, id, await nextSessionId(control));
    phone.destroy();
    expect(await data.closed(), RelayCloseCodes.normal);
    expect(data.channel.closeReason, 'Peer disconnected');
    await eventually(() => relay.sessionCount == 0);
  });

  test('a Host data socket that drops without a close frame closes the '
      'phone with 1000', () async {
    final id = await newHostId();
    final control = await connectControl(relay, id);
    final phone = await connectPhone(relay, id);
    final data = await rawUpgrade(
      relay,
      'v1/host/session?id=$id&sid=${await nextSessionId(control)}',
    );
    data.destroy();
    expect(await phone.closed(), RelayCloseCodes.normal);
    await eventually(() => relay.sessionCount == 0);
  });

  test('a Host going offline ends waiting sessions with 4404 but keeps '
      'attached ones', () async {
    final id = await newHostId();
    final control = await connectControl(relay, id);
    final attachedPhone = await connectPhone(relay, id);
    final data = await connectData(relay, id, await nextSessionId(control));
    final waitingPhone = await connectPhone(relay, id);
    await nextSessionId(control);

    await control.close();
    expect(await waitingPhone.closed(), RelayCloseCodes.hostOffline);
    await eventually(() => relay.hostCount == 0 && relay.sessionCount == 1);

    attachedPhone.send('still here');
    expect(await data.next(), 'still here');
    data.send('me too');
    expect(await attachedPhone.next(), 'me too');
  });

  test('an unknown or already attached session is refused with 4404', () async {
    final id = await newHostId();
    final control = await connectControl(relay, id);
    final unknown = await connectData(relay, id, await newHostId());
    expect(await unknown.closed(), RelayCloseCodes.hostOffline);

    await connectPhone(relay, id);
    final sid = await nextSessionId(control);
    await connectData(relay, id, sid);
    final duplicate = await connectData(relay, id, sid);
    expect(await duplicate.closed(), RelayCloseCodes.hostOffline);
  });

  test('bad ids and unknown paths are refused before upgrading', () async {
    for (final path in [
      'v1/host?id=short',
      'v1/host',
      'v1/client?id=${'x' * 23}',
      'v1/client?id=bad%20id%20with%20spaces1',
      'v1/host/session?id=${await newHostId()}',
      'v1/host/session?id=${await newHostId()}&sid=nope',
      'v2/host?id=${await newHostId()}',
    ]) {
      final channel = WebSocketChannel.connect(relayUri(relay, path));
      await expectLater(
        channel.ready,
        throwsA(isA<WebSocketChannelException>()),
        reason: path,
      );
    }
  });

  test('a control socket needs a key that matches its id', () async {
    final id = await newHostId();
    final other = await newHostId();
    for (final path in [
      'v1/host?id=$id',
      'v1/host?id=$id&key=short',
      // A real key, but not the one this id comes from.
      'v1/host?id=$id&key=${hostKeyText(other)}',
    ]) {
      final channel = WebSocketChannel.connect(relayUri(relay, path));
      await expectLater(
        channel.ready,
        throwsA(isA<WebSocketChannelException>()),
        reason: path,
      );
    }
  });

  test('knowing the id and public key without the private key cannot take '
      'over a Host', () async {
    final id = await newHostId();
    final control = await connectControl(relay, id);

    // The attacker knows the id and public key (both in the QR code) but
    // answers the challenge with a key of its own.
    final attacker = await connectUnproven(relay, id);
    await answerChallenge(attacker, id, await NoiseKeyPair.generate());
    expect(await attacker.closed(), RelayCloseCodes.proofFailed);

    // The real Host is still registered and still hears about phones.
    expect(relay.hostCount, 1);
    final phone = await connectPhone(relay, id);
    final sid = await nextSessionId(control);
    final data = await connectData(relay, id, sid);
    phone.send('hi');
    expect(await data.next(), 'hi');
  });

  test('a control socket that never answers the challenge is closed', () async {
    await relay.stop();
    relay = await startRelay(
      RelayServer(proofTimeout: const Duration(milliseconds: 200)),
    );
    final id = await newHostId();
    final silent = await connectUnproven(relay, id);
    final challenge = jsonDecode(await silent.next() as String) as Map;
    expect(challenge['type'], 'challenge');
    expect(await silent.closed(), RelayCloseCodes.proofFailed);
    expect(relay.hostCount, 0);
    // A phone can't reach a Host that never proved itself.
    final phone = await connectPhone(relay, id);
    expect(await phone.closed(), RelayCloseCodes.hostOffline);
  });

  test('a frame far over the limit is cut off before it is buffered', () async {
    await relay.stop();
    relay = await startRelay(RelayServer(maxFrameBytes: 1000));
    final id = await newHostId();
    final control = await connectControl(relay, id);
    final phone = await rawUpgrade(relay, 'v1/client?id=$id');
    final data = await connectData(relay, id, await nextSessionId(control));
    // A binary frame header claiming 1 GiB: the relay drops the socket on
    // the header alone instead of waiting to buffer it.
    phone.add([0x82, 0xFF, 0, 0, 0, 0, 0x40, 0, 0, 0, 1, 2, 3, 4]);
    await phone.flush();
    expect(await data.closed(), RelayCloseCodes.normal);
    await eventually(() => relay.sessionCount == 0);
    phone.destroy();
  });

  test('stop closes every socket', () async {
    final id = await newHostId();
    final control = await connectControl(relay, id);
    final phone = await connectPhone(relay, id);
    await nextSessionId(control);
    await relay.stop();
    expect(await phone.closed(), RelayCloseCodes.relayStopping);
    expect(await control.closed(), RelayCloseCodes.relayStopping);
    relay = await startRelay(RelayServer());
  });
}
