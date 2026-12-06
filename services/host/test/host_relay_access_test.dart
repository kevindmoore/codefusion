import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/host_service.dart';
import 'package:codefusion_relay/codefusion_relay.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';

/// A phone away from home: Host and phone both connect out to a relay, and
/// the session between them is end-to-end encrypted.
void main() {
  const token = 'test-access-token-0123456789abcdef';
  late Directory dir;
  late RelayServer relay;
  late CodeFusionDatabase db;
  late CodeFusionHostService host;
  late HostClient local;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cf_relay_');
    relay = RelayServer();
    await relay.start(port: 0);
    File('${dir.path}/remote.json').writeAsStringSync(
      jsonEncode({'relayUrl': 'http://127.0.0.1:${relay.port}'}),
    );
    db = CodeFusionDatabase(NativeDatabase.memory());
    host = CodeFusionHostService(
      db: db,
      accessToken: token,
      remoteConfigFile: File('${dir.path}/remote.json'),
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
    await relay.stop();
    await db.close();
    await dir.delete(recursive: true);
  });

  Future<RemoteAccessInfo> connectedInfo() async {
    for (var i = 0; i < 50; i++) {
      final info = await local.remoteAccessInfo();
      if (info.relayStatus == 'connected') return info;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    fail('Host never connected to the relay');
  }

  test('a phone reaches the Host through the relay', () async {
    final info = await connectedInfo();
    expect(relay.hostCount, 1);
    final phone = HostClient(
      Uri.parse(info.phoneRelayUrl!),
      accessToken: token,
      hostKey: info.publicKey,
    );
    await phone.connect();
    expect(await phone.listProjects(), isEmpty);

    // A large reply (several encrypted records) arrives intact.
    final project = await local.addProject(dir.path);
    final listed = await phone.listProjects();
    expect(listed.single.id, project.id);
    await phone.disconnect();
  });

  test('with Wi-Fi down, the phone falls back to the relay', () async {
    final info = await connectedInfo();
    final dead = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final deadPort = dead.port;
    await dead.close();

    final phone = HostClient(
      Uri.parse('ws://127.0.0.1:$deadPort'),
      accessToken: token,
      hostKey: info.publicKey,
      alternateUris: [Uri.parse(info.phoneRelayUrl!)],
    );
    await phone.connect();
    expect(phone.connectedUri.toString(), info.phoneRelayUrl);
    expect(await phone.listProjects(), isEmpty);
    await phone.disconnect();
  });

  test('turning the relay off disconnects from it', () async {
    await connectedInfo();
    final after = await local.configureRemoteAccess(relayUrl: '');
    expect(after.relayStatus, 'off');
    expect(after.phoneRelayUrl, isNull);
    for (var i = 0; i < 50 && relay.hostCount > 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(relay.hostCount, 0);
  });
}
