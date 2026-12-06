import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:codefusion/services/tunnel_rediscovery.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const token = 'host-token-0123456789abcdef';
  final lan = Uri.parse('ws://192.168.1.20:7421');
  final oldTunnel = Uri.parse('wss://old-name.trycloudflare.com');
  final newTunnel = Uri.parse('wss://new-name.trycloudflare.com');

  BeaconBoard boardWith(List<String> posts) => BeaconBoard(
    transport: (method, uri, {body}) async => (
      status: 200,
      body: posts.map((m) => '{"event":"message","message":"$m"}').join('\n'),
    ),
  );

  test('the finder returns the newest address sealed with the token', () async {
    final finder = TunnelAddressFinder(
      accessToken: token,
      board: boardWith([
        TunnelBeacon.seal(newTunnel, token, at: DateTime(2026, 12, 6, 2)),
        TunnelBeacon.seal(oldTunnel, token, at: DateTime(2026, 12, 6, 1)),
        // Someone else's post on the same topic is ignored.
        TunnelBeacon.seal(Uri.parse('wss://evil.example'), 'other-token'),
      ]),
    );
    expect(await finder.find(), newTunnel);
    expect(
      await TunnelAddressFinder(
        accessToken: token,
        board: boardWith([]),
      ).find(),
      isNull,
    );
  });

  test('a found tunnel replaces the old one and is saved', () async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final endpoints = HostEndpointService();
    final client = HostClient(
      lan,
      accessToken: token,
      hostKey: 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
      alternateUris: [oldTunnel],
    );
    TunnelRediscovery.attach(
      client,
      endpoints,
      finder: (t) => TunnelAddressFinder(
        accessToken: t,
        board: boardWith([TunnelBeacon.seal(newTunnel, t)]),
      ),
    );
    expect(await client.discoverUri!(), newTunnel);

    client.onDiscovered!(newTunnel);
    expect(client.alternateUris, [newTunnel]);
    await Future<void>.delayed(Duration.zero);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('host_alternate_urls_v1'), ['$newTunnel']);
  });

  test('without a token there is nothing to look up', () async {
    final client = HostClient(lan, hostKey: 'k');
    TunnelRediscovery.attach(
      client,
      HostEndpointService(),
      finder: (t) => fail('must not look up without a token'),
    );
    expect(await client.discoverUri!(), isNull);
  });

  test('other fallbacks such as a relay are kept', () {
    final relay = Uri.parse('wss://relay.example.com/v1/client?id=x');
    expect(TunnelRediscovery.withTunnel([oldTunnel, relay], newTunnel), [
      relay,
      newTunnel,
    ]);
  });
}
