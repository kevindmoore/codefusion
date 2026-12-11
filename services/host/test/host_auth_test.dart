import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/host_access_token.dart';
import 'package:codefusion_host/src/host_service.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  group('HostAccessToken', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('cf_tok_'));
    tearDown(() => dir.delete(recursive: true));

    test('creates an owner-only token file and reuses it', () async {
      final file = File('${dir.path}/host_token');
      final first = await HostAccessToken.loadOrCreate(file);
      expect(first.length, greaterThanOrEqualTo(40));
      // Windows has no Unix modes; the profile folder's ACL keeps it private.
      if (!Platform.isWindows) {
        expect(file.statSync().modeString(), 'rw-------');
      }
      expect(await HostAccessToken.loadOrCreate(file), first);
    });

    test('override wins, is not persisted, and must be long enough', () async {
      final file = File('${dir.path}/host_token');
      final token = await HostAccessToken.loadOrCreate(
        file,
        override: 'override-token-0123456789',
      );
      expect(token, 'override-token-0123456789');
      expect(file.existsSync(), isFalse);
      expect(
        () => HostAccessToken.loadOrCreate(file, override: 'short'),
        throwsArgumentError,
      );
    });

    test('matches only the exact token', () {
      expect(HostAccessToken.matches('abc', 'abc'), isTrue);
      expect(HostAccessToken.matches('abc', 'abd'), isFalse);
      expect(HostAccessToken.matches('abc', 'abcd'), isFalse);
      expect(HostAccessToken.matches('abc', ''), isFalse);
      expect(HostAccessToken.matches('abc', null), isFalse);
      expect(HostAccessToken.matches('abc', 42), isFalse);
    });
  });

  group('Host WebSocket authentication', () {
    const token = 'test-access-token-0123456789abcdef';
    late CodeFusionDatabase db;
    late CodeFusionHostService host;
    late Uri uri;

    setUp(() async {
      db = CodeFusionDatabase(NativeDatabase.memory());
      host = CodeFusionHostService(db: db, accessToken: token);
      await host.start();
      uri = Uri.parse('ws://127.0.0.1:${host.port}');
    });

    tearDown(() async {
      await host.stop();
      await db.close();
    });

    test('rejects a client with no token', () async {
      final client = HostClient(uri);
      addTearDown(client.dispose);
      await expectLater(
        client.connect(),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'Authentication required',
          ),
        ),
      );
      expect(client.isConnected, isFalse);
    });

    test('rejects a client with the wrong token', () async {
      final client = HostClient(uri, accessToken: 'wrong-token-0123456789');
      addTearDown(client.dispose);
      await expectLater(
        client.connect(),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            'Invalid access token',
          ),
        ),
      );
      expect(client.isConnected, isFalse);
    });

    test('serves a client with the right token', () async {
      final client = HostClient(uri, accessToken: token);
      addTearDown(client.dispose);
      await client.connect();
      final project = await client.addProject('/tmp/cf-auth-project');
      expect((await client.listProjects()).single.id, project.id);
    });

    test('unauthenticated sockets get no events and are closed', () async {
      final raw = WebSocketChannel.connect(uri);
      await raw.ready;
      final received = <String>[];
      final closed = Completer<int?>();
      raw.stream.listen(
        (m) => received.add(m as String),
        onDone: () => closed.complete(raw.closeCode),
      );

      final client = HostClient(uri, accessToken: token);
      addTearDown(client.dispose);
      await client.connect();
      await client.addProject('/tmp/cf-auth-events');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(received, isEmpty, reason: 'no broadcast before auth');

      // A request without authenticating is refused and the socket closed.
      raw.sink.add(
        jsonEncode(
          const HostEnvelope(
            type: HostEnvelopeType.request,
            method: HostMethods.projectList,
            requestId: 'r1',
          ).toJson(),
        ),
      );
      expect(await closed.future.timeout(const Duration(seconds: 5)), 4401);
      expect(received.single, contains('Authentication required'));
      expect(received.single, isNot(contains('cf-auth-events')));
    });

    test(
      'malformed frames close the socket without taking the Host down',
      () async {
        final raw = WebSocketChannel.connect(uri);
        await raw.ready;
        final closed = Completer<void>();
        raw.stream.listen((_) {}, onDone: closed.complete);
        raw.sink.add('this is not json');
        await closed.future.timeout(const Duration(seconds: 5));

        final client = HostClient(uri, accessToken: token);
        addTearDown(client.dispose);
        await client.connect();
        expect(await client.listProjects(), isEmpty);
      },
    );
  });
}
