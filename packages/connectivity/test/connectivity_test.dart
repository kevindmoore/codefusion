import 'package:connectivity/connectivity.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  test('PairingCodec encodes and decodes #offer fragment', () {
    final offer = PairingOffer(
      serverId: 'srv-1',
      hostEndpoint: 'ws://192.168.1.50:7420',
      daemonPublicKeyB64: 'abc123==',
      expiresAt: DateTime.utc(2026, 12, 2),
    );
    final uri = PairingCodec.encodeOfferFragment(offer);
    expect(uri, startsWith('codefusion://pair#offer='));
    final decoded = PairingCodec.decodeOfferFragment(uri);
    expect(decoded.serverId, 'srv-1');
    expect(decoded.hostEndpoint, 'ws://192.168.1.50:7420');
  });
}
