import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/remote/lan_listener.dart';
import 'package:connectivity/connectivity.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  late NoiseKeyPair key;
  late LanListener lan;
  late List<SecureWebSocketChannel> sessions;
  late Uri uri;

  setUp(() async {
    key = await NoiseKeyPair.generate();
    sessions = [];
    lan = LanListener(
      hostKey: key,
      onClient: (c) => sessions.add(c as SecureWebSocketChannel),
      log: HostLog.none(),
      address: InternetAddress.loopbackIPv4,
    );
    await lan.start(0);
    uri = Uri.parse('ws://127.0.0.1:${lan.port}');
  });
  tearDown(() => lan.stop());

  Future<SecureWebSocketChannel> phone() => SecureWebSocketChannel.initiate(
    WebSocketChannel.connect(uri),
    hostPublicKey: key.publicKey,
  );

  test('a frame announcing gigabytes is refused at its header', () async {
    final socket = await Socket.connect(
      InternetAddress.loopbackIPv4,
      lan.port!,
    );
    final received = <int>[];
    final closed = Completer<void>();
    socket.listen(
      received.addAll,
      onDone: closed.complete,
      onError: (_) => closed.complete(),
    );
    socket.write(
      'GET / HTTP/1.1\r\nHost: 127.0.0.1\r\nUpgrade: websocket\r\n'
      'Connection: Upgrade\r\nSec-WebSocket-Version: 13\r\n'
      'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n\r\n',
    );
    // Binary frame, masked, 64-bit length 4 GiB, then a little payload.
    socket.add([0x82, 0xff, 0, 0, 0, 1, 0, 0, 0, 0, 1, 2, 3, 4, 9, 9, 9]);
    await closed.future.timeout(const Duration(seconds: 5));
    expect(utf8.decode(received, allowMalformed: true), contains(' 101 '));
    socket.destroy();

    // The listener still serves phones afterwards.
    final ok = await phone();
    await ok.sink.close();
  });

  test('before the access token, a phone may send only a few KB', () async {
    final p = await phone();
    await _until(() => sessions.length == 1);
    final host = sessions.single;
    expect(host.maxMessageBytes, SecureWebSocketChannel.preAuthMaxMessageBytes);
    final got = host.stream.toList();
    p.sink.add('x' * 100000);
    expect(await got.timeout(const Duration(seconds: 5)), isEmpty);
    await p.stream.drain<void>().timeout(const Duration(seconds: 5));
    expect(p.closeCode, SecureWebSocketChannel.closeSecurityError);

    // Once admitted (the Host lifts the cap), large messages are fine.
    final p2 = await phone();
    await _until(() => sessions.length == 2);
    sessions[1].maxMessageBytes = SecureRecordCodec.defaultMaxMessageBytes;
    final first = sessions[1].stream.first;
    p2.sink.add('y' * 100000);
    expect((await first.timeout(const Duration(seconds: 5))).length, 100000);
    await p2.sink.close();
  });

  test('connections stuck in the handshake are limited', () async {
    final stuck = <WebSocketChannel>[];
    for (var i = 0; i < LanListener.maxHandshaking; i++) {
      final c = WebSocketChannel.connect(uri);
      await c.ready;
      stuck.add(c);
    }
    final extra = WebSocketChannel.connect(uri);
    await expectLater(extra.ready, throwsA(anything));
    for (final c in stuck) {
      await c.sink.close();
    }
  });
}

Future<void> _until(bool Function() condition) async {
  for (var i = 0; i < 300 && !condition(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(condition(), isTrue, reason: 'timed out waiting');
}
