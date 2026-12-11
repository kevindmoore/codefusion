import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/host_service.dart';
import 'package:codefusion_host/src/remote/host_identity.dart';
import 'package:codefusion_host/src/remote/relay_connector.dart';
import 'package:connectivity/connectivity.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  group('HostIdentity', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('cf_id_'));
    tearDown(() => dir.delete(recursive: true));

    test('is created owner-only and reloads the same key and id', () async {
      final file = File('${dir.path}/host_identity.json');
      final first = await HostIdentity.loadOrCreate(file);
      // Windows has no Unix modes; the profile folder's ACL keeps it private.
      if (!Platform.isWindows) {
        expect(file.statSync().modeString(), 'rw-------');
      }
      expect(first.hostId, matches(RegExp(r'^[A-Za-z0-9_-]{22}$')));
      final again = await HostIdentity.loadOrCreate(file);
      expect(again.hostId, first.hostId);
      expect(again.publicKeyB64, first.publicKeyB64);
      expect(first.hostId, RelayHostProof.hostIdFor(first.key.publicKey));
    });

    test('an older file with a random id gets the id derived from its key, '
        'keeping the key', () async {
      final file = File('${dir.path}/host_identity.json');
      final created = await HostIdentity.loadOrCreate(file);
      final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      json['hostId'] = 'AAAAAAAAAAAAAAAAAAAAAA';
      file.writeAsStringSync(jsonEncode(json));
      final loaded = await HostIdentity.loadOrCreate(file);
      expect(loaded.publicKeyB64, created.publicKeyB64);
      expect(loaded.hostId, RelayHostProof.hostIdFor(loaded.key.publicKey));
    });

    test('refuses to replace an unreadable identity', () async {
      final file = File('${dir.path}/host_identity.json')
        ..writeAsStringSync('not json');
      await expectLater(
        HostIdentity.loadOrCreate(file),
        throwsA(isA<FileSystemException>()),
      );
      expect(file.readAsStringSync(), 'not json');
    });
  });

  group('RelayConnector addresses', () {
    test('normalizes the relay address and builds phone URLs', () {
      final base = RelayConnector.parseBase('https://relay.example.com/')!;
      expect(base.toString(), 'wss://relay.example.com');
      expect(RelayConnector.parseBase('relay.example.com')!.scheme, 'wss');
      expect(RelayConnector.parseBase('ftp://x'), isNull);
      expect(RelayConnector.parseBase('https://r.example.com?a=1'), isNull);
      expect(
        RelayConnector.phoneUri(base, 'abcdefghijklmnopqrstuv').toString(),
        'wss://relay.example.com/v1/client?id=abcdefghijklmnopqrstuv',
      );
    });
  });

  group('Same-network phone access', () {
    const token = 'test-access-token-0123456789abcdef';
    late Directory dir;
    late CodeFusionDatabase db;
    late CodeFusionHostService host;
    late Uri localUri;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('cf_remote_');
      // Port 0 lets the test pick a free port; the RPC requires 1024+.
      File('${dir.path}/remote.json')
          .writeAsStringSync(jsonEncode({'lanEnabled': true, 'lanPort': 0}));
      db = CodeFusionDatabase(NativeDatabase.memory());
      host = CodeFusionHostService(
        db: db,
        accessToken: token,
        identityFile: File('${dir.path}/host_identity.json'),
        remoteConfigFile: File('${dir.path}/remote.json'),
        lanAddress: InternetAddress.loopbackIPv4,
      );
      await host.start();
      localUri = Uri.parse('ws://127.0.0.1:${host.port}');
    });

    tearDown(() async {
      await host.stop();
      await db.close();
      await dir.delete(recursive: true);
    });

    Future<RemoteAccessInfo> info() async {
      final local = HostClient(localUri, accessToken: token);
      await local.connect();
      final result = await local.remoteAccessInfo();
      await local.disconnect();
      return result;
    }

    Uri lanUri(RemoteAccessInfo i) => Uri.parse('ws://127.0.0.1:${i.lanPort}');

    test('reports the key, id and listening state', () async {
      final i = await info();
      expect(i.lanEnabled, isTrue);
      expect(i.lanListening, isTrue);
      expect(i.lanPort, isNot(0));
      expect(i.relayStatus, 'off');
      expect(HostChannelOpener.decodeHostKey(i.publicKey), hasLength(32));
      expect(i.hostId, matches(RegExp(r'^[A-Za-z0-9_-]{22}$')));
    });

    test(
      'a phone whose saved addresses are dead finds the Host again',
      () async {
        final i = await info();
        // The tunnel moved: the saved address no longer answers.
        final dead = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        final deadUri = Uri.parse('ws://127.0.0.1:${dead.port}');
        await dead.close();
        Uri? saved;
        final phone = HostClient(
          deadUri,
          accessToken: token,
          hostKey: i.publicKey,
          discoverUri: () async => lanUri(i),
          onDiscovered: (u) => saved = u,
        );
        await phone.connect();
        expect(phone.connectedUri, lanUri(i));
        expect(saved, lanUri(i));
        expect(await phone.listProjects(), isEmpty);
        await phone.disconnect();
      },
    );

    test('a found address that leads to another Host is refused', () async {
      final i = await info();
      final dead = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final deadUri = Uri.parse('ws://127.0.0.1:${dead.port}');
      await dead.close();
      final otherKey = base64Url.encode(List.filled(32, 7));
      Uri? saved;
      final phone = HostClient(
        deadUri,
        accessToken: token,
        hostKey: otherKey,
        discoverUri: () async => lanUri(i),
        onDiscovered: (u) => saved = u,
      );
      await expectLater(phone.connect(), throwsA(anything));
      expect(saved, isNull);
      expect(phone.isConnected, isFalse);
    });

    test(
      'an encrypted phone with the token is served and gets events',
      () async {
        final i = await info();
        final phone = HostClient(
          lanUri(i),
          accessToken: token,
          hostKey: i.publicKey,
        );
        await phone.connect();
        expect(await phone.listProjects(), isEmpty);

        // A change made from the Mac reaches the phone as an event.
        final event = phone.events.firstWhere(
          (e) => e.method == HostMethods.eventProjectUpdated,
        );
        final local = HostClient(localUri, accessToken: token);
        await local.connect();
        await local.addProject(dir.path);
        expect(
          (await event.timeout(const Duration(seconds: 5))).method,
          HostMethods.eventProjectUpdated,
        );
        await local.disconnect();
        await phone.disconnect();
      },
    );

    test('the encrypted channel still requires the access token', () async {
      final i = await info();
      final phone = HostClient(
        lanUri(i),
        accessToken: 'wrong-token-0123456789abcdef',
        hostKey: i.publicKey,
      );
      await expectLater(phone.connect(), throwsStateError);
      expect(phone.isConnected, isFalse);
    });

    test('a plain client is dropped before reaching the Host', () async {
      final i = await info();
      final raw = WebSocketChannel.connect(lanUri(i));
      await raw.ready;
      raw.sink.add(
        jsonEncode(
          const HostEnvelope(
            type: HostEnvelopeType.request,
            method: HostMethods.hostAuthenticate,
            requestId: 'r1',
            payload: {'token': token},
          ).toJson(),
        ),
      );
      final frames = await raw.stream.toList();
      expect(frames, isEmpty);
      expect(raw.closeCode, SecureWebSocketChannel.closeSecurityError);
    });

    test('a client pinned to another key cannot connect', () async {
      final i = await info();
      final other = await NoiseKeyPair.generate();
      final phone = HostClient(
        lanUri(i),
        accessToken: token,
        hostKey: base64Url.encode(other.publicKey),
      );
      await expectLater(phone.connect(), throwsA(anything));
    });

    test('turning it off ends phone sessions and stops listening', () async {
      final i = await info();
      final phone = HostClient(
        lanUri(i),
        accessToken: token,
        hostKey: i.publicKey,
      );
      await phone.connect();
      final closed = Completer<void>();
      phone.events.listen((_) {}, onDone: closed.complete);

      final local = HostClient(localUri, accessToken: token);
      await local.connect();
      final after = await local.configureRemoteAccess(lanEnabled: false);
      expect(after.lanListening, isFalse);
      expect(after.lanAddresses, isEmpty);
      await local.disconnect();

      // The phone's socket is gone, so a request fails instead of hanging.
      await expectLater(
        phone.listProjects().timeout(const Duration(seconds: 5)),
        throwsStateError,
      );
      await expectLater(
        HostClient(
          lanUri(i),
          accessToken: token,
          hostKey: i.publicKey,
        ).connect(),
        throwsA(anything),
      );
    });

    test('rejects a relay address that is not a web address', () async {
      final local = HostClient(localUri, accessToken: token);
      await local.connect();
      await expectLater(
        local.configureRemoteAccess(relayUrl: 'ftp://nope'),
        throwsStateError,
      );
      await local.disconnect();
    });
  });

  group('RelayConnector key proof', () {
    test('answers the relay challenge with a proof the relay accepts, and '
        'only then reports connected', () async {
      final hostKey = await NoiseKeyPair.generate();
      final hostId = RelayHostProof.hostIdFor(hostKey.publicKey);
      final verified = Completer<bool>();
      Map<String, String>? query;

      // A stand-in relay: challenges the control socket and checks the proof.
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        query = request.uri.queryParameters;
        final socket = await WebSocketTransformer.upgrade(request);
        final challenge = await RelayHostProof.newChallenge();
        socket.add(
          jsonEncode({
            'type': 'challenge',
            'key': RelayHostProof.encode(challenge.key.publicKey),
            'nonce': RelayHostProof.encode(challenge.nonce),
          }),
        );
        socket.listen((raw) {
          final msg = jsonDecode(raw as String) as Map<String, Object?>;
          final ok = RelayHostProof.verify(
            relayKey: challenge.key,
            hostPublicKey: RelayHostProof.decode(query!['key'])!,
            hostId: query!['id']!,
            nonce: challenge.nonce,
            proof: msg['mac'] as String?,
          );
          verified.complete(ok);
          if (ok) socket.add(jsonEncode({'type': 'registered'}));
        });
      });

      final connector = RelayConnector(
        relayBase: Uri.parse('ws://127.0.0.1:${server.port}'),
        hostId: hostId,
        hostKey: hostKey,
        onClient: (_) {},
        log: HostLog.none(),
      );
      addTearDown(connector.stop);
      connector.start();

      expect(await verified.future.timeout(const Duration(seconds: 5)), isTrue);
      expect(query!['id'], hostId);
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (connector.status != 'connected') {
        if (DateTime.now().isAfter(deadline)) fail('never connected');
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
  });

  group('HostClient fallback addresses', () {
    test('falls back to the next address when the first is down', () async {
      final db = CodeFusionDatabase(NativeDatabase.memory());
      final host = CodeFusionHostService(
        db: db,
        accessToken: 'tok-0123456789abcdef',
      );
      await host.start();
      addTearDown(() async {
        await host.stop();
        await db.close();
      });
      final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final deadPort = closed.port;
      await closed.close();

      final client = HostClient(
        Uri.parse('ws://127.0.0.1:$deadPort'),
        accessToken: 'tok-0123456789abcdef',
        alternateUris: [Uri.parse('ws://127.0.0.1:${host.port}')],
      );
      await client.connect();
      expect(client.connectedUri?.port, host.port);
      await client.disconnect();
    });
  });
}
