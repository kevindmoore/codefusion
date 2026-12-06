import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity/connectivity.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// A stand-in Host: answers every request until [answering] is turned off,
/// which leaves the socket open but silent, like a half-open connection.
class _FakeHost {
  _FakeHost({this.key});

  final NoiseKeyPair? key;
  late HttpServer _http;
  bool answering = true;
  int accepted = 0;
  final closed = <Completer<void>>[];

  Uri get uri => Uri.parse('ws://127.0.0.1:${_http.port}');

  Future<void> start() async {
    _http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _http.listen((req) async {
      accepted++;
      final done = Completer<void>();
      closed.add(done);
      final raw = IOWebSocketChannel(await WebSocketTransformer.upgrade(req));
      final WebSocketChannel ch = key == null
          ? raw
          : await SecureWebSocketChannel.accept(raw, hostKey: key!);
      ch.stream.listen(
        (data) {
          if (!answering) return;
          final req = HostEnvelope.fromJson(
            (jsonDecode(data as String) as Map).cast<String, Object?>(),
          );
          ch.sink.add(
            jsonEncode(
              HostEnvelope(
                type: HostEnvelopeType.response,
                method: req.method,
                requestId: req.requestId,
                payload: const {'ok': true},
              ).toJson(),
            ),
          );
        },
        onDone: done.complete,
        onError: (_) {},
      );
    });
  }

  Future<void> stop() => _http.close(force: true);
}

HostClient _client(_FakeHost host, {String? hostKey}) => HostClient(
  host.uri,
  hostKey: hostKey,
  heartbeatInterval: const Duration(milliseconds: 50),
  heartbeatTimeout: const Duration(milliseconds: 150),
);

void main() {
  group('heartbeat', () {
    test('a silent Host counts as lost on a plain connection', () async {
      final host = _FakeHost();
      await host.start();
      final client = _client(host);
      await client.connect();
      final lost = client.connectionLost.first;

      // Still answering: pings keep the connection.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(client.isConnected, isTrue);

      host.answering = false;
      await lost.timeout(const Duration(seconds: 2));
      expect(client.isConnected, isFalse);
      await client.dispose();
      await host.stop();
    });

    test(
      'a silent Host counts as lost through the encrypted channel',
      () async {
        final key = await NoiseKeyPair.generate();
        final host = _FakeHost(key: key);
        await host.start();
        final client = _client(host, hostKey: base64Url.encode(key.publicKey));
        await client.connect();
        final lost = client.connectionLost.first;

        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(client.isConnected, isTrue);

        host.answering = false;
        await lost.timeout(const Duration(seconds: 2));
        expect(client.isConnected, isFalse);
        await client.dispose();
        await host.stop();
      },
    );
  });

  group('connect', () {
    test('two connects at once open one socket', () async {
      final host = _FakeHost();
      await host.start();
      final client = HostClient(host.uri, heartbeatInterval: null);

      await Future.wait([client.connect(), client.connect()]);

      expect(host.accepted, 1);
      expect(client.isConnected, isTrue);
      await client.dispose();
      await host.stop();
    });

    test('connecting again closes the previous socket first', () async {
      final host = _FakeHost();
      await host.start();
      final client = HostClient(host.uri, heartbeatInterval: null);
      var lost = 0;
      final sub = client.connectionLost.listen((_) => lost++);

      await client.connect();
      await client.connect();

      expect(host.accepted, 2);
      await host.closed.first.future.timeout(const Duration(seconds: 2));
      expect(client.isConnected, isTrue);
      // Replacing the connection on purpose is not a drop.
      expect(lost, 0);
      await sub.cancel();
      await client.dispose();
      await host.stop();
    });
  });
}
