import 'dart:convert';

import 'package:host_client/host_client.dart';
import 'package:test/test.dart';

void main() {
  const token = 'host-token-0123456789abcdef';
  final real = Uri.parse('wss://real-name.trycloudflare.com');

  test('a topic flooded with posts that do not open still finds the Host '
      'address', () async {
    String line(String m) => jsonEncode({'event': 'message', 'message': m});
    final forged = TunnelBeacon.seal(
      Uri.parse('wss://evil.example'),
      'not-the-token',
      at: DateTime(2030),
    );
    Uri? requested;
    final board = BeaconBoard(
      transport: (method, uri, {body}) async {
        requested = uri;
        return (
          status: 200,
          body: [
            line(TunnelBeacon.seal(real, token, at: DateTime(2026, 12, 6))),
            // Far more junk than the reader would ever keep.
            for (var i = 0; i < BeaconBoard.maxKept * 20; i++) line(forged),
            line('not even base64 !!'),
          ].join('\n'),
        );
      },
    );
    final finder = TunnelAddressFinder(accessToken: token, board: board);
    expect(await finder.find(), real);
    expect(requested!.queryParameters['since'], BeaconBoard.recentWindow);
  });
}
