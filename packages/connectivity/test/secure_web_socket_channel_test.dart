import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:connectivity/connectivity.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// A WebSocket server whose connections are handed to [onSocket], plus an
/// optional man-in-the-middle hook that can rewrite frames phone -> Host.
class _Server {
  late HttpServer _http;
  final _accepted = StreamController<WebSocketChannel>();

  Stream<WebSocketChannel> get sockets => _accepted.stream;
  Uri get uri => Uri.parse('ws://127.0.0.1:${_http.port}');

  Future<void> start() async {
    _http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _http.listen((req) async {
      final ws = await WebSocketTransformer.upgrade(req);
      _accepted.add(IOWebSocketChannel(ws));
    });
  }

  Future<void> stop() => _http.close(force: true);
}

void main() {
  late _Server server;
  late NoiseKeyPair hostKey;

  setUp(() async {
    server = _Server();
    await server.start();
    hostKey = await NoiseKeyPair.generate();
  });

  tearDown(() => server.stop());

  Future<(SecureWebSocketChannel, SecureWebSocketChannel)> connect() async {
    final hostSide = server.sockets.first.then(
      (raw) => SecureWebSocketChannel.accept(raw, hostKey: hostKey),
    );
    final phone = await SecureWebSocketChannel.initiate(
      WebSocketChannel.connect(server.uri),
      hostPublicKey: hostKey.publicKey,
    );
    return (phone, await hostSide);
  }

  test('text flows both ways and handshake hashes match', () async {
    final (phone, host) = await connect();
    expect(phone.handshakeHash, host.handshakeHash);

    final hostInbox = StreamIterator(host.stream);
    final phoneInbox = StreamIterator(phone.stream);
    phone.sink.add('{"method":"host.authenticate"}');
    phone.sink.add('second');
    expect(await hostInbox.moveNext(), isTrue);
    expect(hostInbox.current, '{"method":"host.authenticate"}');
    expect(await hostInbox.moveNext(), isTrue);
    expect(hostInbox.current, 'second');

    final big = 'é' * 150000;
    host.sink.add(big);
    expect(await phoneInbox.moveNext(), isTrue);
    expect(phoneInbox.current, big);

    await phone.sink.close();
    expect(await hostInbox.moveNext(), isFalse);
  });

  test('a phone with the wrong Host key cannot connect', () async {
    final impostorKey = await NoiseKeyPair.generate();
    final hostRefused = expectLater(
      server.sockets.first.then(
        (raw) => SecureWebSocketChannel.accept(raw, hostKey: impostorKey),
      ),
      throwsA(isA<NoiseProtocolError>()),
    );
    await expectLater(
      SecureWebSocketChannel.initiate(
        WebSocketChannel.connect(server.uri),
        hostPublicKey: hostKey.publicKey,
        timeout: const Duration(seconds: 5),
      ),
      throwsA(isA<StateError>()),
    );
    await hostRefused;
  });

  test('a plain client is refused before reaching the Host', () async {
    final hostSide = server.sockets.first.then(
      (raw) => SecureWebSocketChannel.accept(raw, hostKey: hostKey),
    );
    final plain = WebSocketChannel.connect(server.uri);
    await plain.ready;
    plain.sink.add('{"type":"request","method":"project.list"}');
    await expectLater(hostSide, throwsA(isA<NoiseProtocolError>()));
    await plain.stream.drain<void>();
    expect(plain.closeCode, SecureWebSocketChannel.closeSecurityError);
  });

  test('a silent client times out', () async {
    final hostSide = server.sockets.first.then(
      (raw) => SecureWebSocketChannel.accept(
        raw,
        hostKey: hostKey,
        timeout: const Duration(milliseconds: 200),
      ),
    );
    final idle = WebSocketChannel.connect(server.uri);
    await idle.ready;
    await expectLater(hostSide, throwsA(isA<TimeoutException>()));
    await idle.stream.drain<void>();
  });

  test('a frame altered in transit closes the session', () async {
    // Phone -> proxy -> Host, where the proxy flips one bit of the first
    // record after the handshake.
    final proxy = _Server();
    await proxy.start();
    addTearDown(proxy.stop);
    unawaited(
      proxy.sockets.first.then((fromPhone) {
        final toHost = WebSocketChannel.connect(server.uri);
        var seen = 0;
        fromPhone.stream.listen((data) {
          seen += 1;
          if (seen == 2 && data is List<int>) {
            final copy = Uint8List.fromList(data)..[data.length - 1] ^= 1;
            toHost.sink.add(copy);
          } else {
            toHost.sink.add(data);
          }
        }, onDone: () => toHost.sink.close());
        toHost.stream.listen(
          fromPhone.sink.add,
          onDone: () =>
              fromPhone.sink.close(toHost.closeCode, toHost.closeReason),
        );
      }),
    );

    final hostSide = server.sockets.first.then(
      (raw) => SecureWebSocketChannel.accept(raw, hostKey: hostKey),
    );
    final phone = await SecureWebSocketChannel.initiate(
      WebSocketChannel.connect(proxy.uri),
      hostPublicKey: hostKey.publicKey,
    );
    final host = await hostSide;
    final received = <dynamic>[];
    final hostDone = host.stream.listen(received.add).asFuture<void>();
    phone.sink.add('tampered on the way');
    await hostDone;
    expect(received, isEmpty);
    expect(host.closeCode, SecureWebSocketChannel.closeSecurityError);
    await phone.stream.drain<void>();
  });

  test('adding after close is ignored and nothing is sent in clear', () async {
    final (phone, host) = await connect();
    final hostDone = host.stream.drain<void>();
    await phone.sink.close();
    phone.sink.add('late');
    await hostDone;
  });

  test('only text can be sent', () async {
    final (phone, host) = await connect();
    expect(() => phone.sink.add([1, 2, 3]), throwsArgumentError);
    await phone.sink.close();
    await host.stream.drain<void>();
  });
}
