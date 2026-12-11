import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/host_service.dart';
import 'package:codefusion_host/src/remote/tunnel_connector.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';

import 'support/fake_tool.dart';

/// A stand-in for `cloudflared` that prints a quick-tunnel address like the
/// real one (on stderr) and then stays running until it is killed.
String _fakeCloudflared(Directory dir) => FakeTool.write(
  dir,
  'fake_cloudflared',
  sh:
      'echo "args: \$@" > "${dir.path}/args.txt"\n'
      'echo "INF |  https://quiet-wolf-demo.trycloudflare.com  |" >&2\n'
      'exec sleep 60',
  cmd:
      'echo args: %*> "${dir.path}\\args.txt"\n'
      'echo INF ^|  https://quiet-wolf-demo.trycloudflare.com  ^| 1>&2\n'
      '${FakeTool.cmdSleep(60)}',
);

Future<void> _until(bool Function() done) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (!done()) {
    if (DateTime.now().isAfter(deadline)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
}

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('cf_tun_'));
  tearDown(() => dir.delete(recursive: true));

  group('TunnelConnector', () {
    test('reads the address from cloudflared and points it at the port', () {
      final fake = _fakeCloudflared(dir);
      final tunnel = TunnelConnector(
        port: 7421,
        log: HostLog.none(),
        executable: fake,
      )..start();
      addTearDown(tunnel.stop);
      return _until(() => tunnel.status == 'connected').then((_) {
        expect(
          tunnel.phoneUri.toString(),
          'wss://quiet-wolf-demo.trycloudflare.com',
        );
        expect(
          File('${dir.path}/args.txt').readAsStringSync().trim(),
          'args: tunnel --no-autoupdate --url http://127.0.0.1:7421',
        );
      });
    });

    test('reports a missing program and does not retry', () async {
      final tunnel = TunnelConnector(
        port: 7421,
        log: HostLog.none(),
        executable: '${dir.path}/nope',
      )..start();
      addTearDown(tunnel.stop);
      await _until(() => tunnel.status == 'offline');
      expect(tunnel.lastError, contains('Could not start cloudflared'));
      expect(tunnel.phoneUri, isNull);
    });

    test('restarts after cloudflared exits and stop() kills it', () async {
      final fake = FakeTool.write(
        dir,
        'exits',
        sh: 'echo oops >&2\nexit 3',
        cmd: 'echo oops 1>&2\nexit /b 3',
      );
      final tunnel = TunnelConnector(
        port: 7421,
        log: HostLog.none(),
        executable: fake,
        restartDelay: const Duration(milliseconds: 50),
      )..start();
      await _until(() => tunnel.status == 'offline');
      expect(tunnel.lastError, contains('exit 3'));
      // Swapping in a working script shows the retry loop starts it again.
      FakeTool.write(
        dir,
        'exits',
        sh: 'echo "https://back-again.trycloudflare.com" >&2\nexec sleep 60',
        cmd:
            'echo https://back-again.trycloudflare.com 1>&2\n'
            '${FakeTool.cmdSleep(60)}',
      );
      await _until(() => tunnel.status == 'connected');
      expect(tunnel.publicUri?.host, 'back-again.trycloudflare.com');
      await tunnel.stop();
      expect(tunnel.status, 'off');
      expect(tunnel.phoneUri, isNull);
    });
  });

  group('Host tunnel switch', () {
    const token = 'test-access-token-0123456789abcdef';
    late CodeFusionDatabase db;
    late CodeFusionHostService host;
    late HostClient local;
    late List<({String method, Uri uri, String? body})> posts;

    setUp(() async {
      db = CodeFusionDatabase(NativeDatabase.memory());
      posts = [];
      File('${dir.path}/remote.json').writeAsStringSync('{"lanPort":0}');
      host = CodeFusionHostService(
        db: db,
        accessToken: token,
        identityFile: File('${dir.path}/host_identity.json'),
        remoteConfigFile: File('${dir.path}/remote.json'),
        lanAddress: InternetAddress.loopbackIPv4,
        tunnelExecutable: _fakeCloudflared(dir),
        // Never the real public board from a test.
        beaconBoard: BeaconBoard(
          transport: (method, uri, {body}) async {
            posts.add((method: method, uri: uri, body: body));
            return (status: 200, body: '');
          },
        ),
      );
      await host.start();
      local = HostClient(
        Uri.parse('ws://127.0.0.1:${host.port}'),
        accessToken: token,
      );
      await local.connect();
    });

    tearDown(() async {
      await local.disconnect();
      await host.stop();
      await db.close();
    });

    test('is off by default', () async {
      final info = await local.remoteAccessInfo();
      expect(info.tunnelEnabled, isFalse);
      expect(info.tunnelStatus, 'off');
      expect(info.tunnelUrl, isNull);
    });

    test('turning it on gives a wss address; Wi-Fi stays off', () async {
      var info = await local.configureRemoteAccess(tunnelEnabled: true);
      expect(info.tunnelEnabled, isTrue);
      // The listener runs for the tunnel but is not offered on the network.
      expect(info.lanEnabled, isFalse);
      expect(info.lanListening, isFalse);
      expect(info.lanUri, isNull);
      while (info.tunnelStatus != 'connected') {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        info = await local.remoteAccessInfo();
      }
      expect(info.tunnelUrl, 'wss://quiet-wolf-demo.trycloudflare.com');
      final saved = File('${dir.path}/remote.json').readAsStringSync();
      expect(saved, contains('"tunnelEnabled": true'));
    });

    test(
      'posts the new address sealed, so only a paired phone reads it',
      () async {
        await local.configureRemoteAccess(tunnelEnabled: true);
        await _until(() => posts.isNotEmpty);
        final post = posts.single;
        expect(post.method, 'POST');
        expect(post.uri.host, 'ntfy.sh');
        expect(post.uri.path, '/${TunnelBeacon.topic(token)}');
        // The board sees neither the address nor the token.
        expect(post.body, isNot(contains('trycloudflare')));
        expect(post.uri.toString(), isNot(contains(token)));
        final opened = TunnelBeacon.open(post.body!, token)!;
        expect(
          opened.address.toString(),
          'wss://quiet-wolf-demo.trycloudflare.com',
        );
        expect(TunnelBeacon.open(post.body!, 'some-other-token'), isNull);
      },
    );

    test('turning it off clears the address', () async {
      await local.configureRemoteAccess(tunnelEnabled: true);
      final off = await local.configureRemoteAccess(tunnelEnabled: false);
      expect(off.tunnelStatus, 'off');
      expect(off.tunnelUrl, isNull);
    });
  });
}
