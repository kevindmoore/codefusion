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

  test('EncryptedChannel establishes X25519 + ChaCha20-Poly1305 session and detects tampering', () async {
    final hostKeys = await EncryptedChannel.generateIdentityKeyPair();
    final mobileKeys = await EncryptedChannel.generateIdentityKeyPair();

    final hostPub = await EncryptedChannel.extractPublicKeyBase64(hostKeys);
    final mobilePub = await EncryptedChannel.extractPublicKeyBase64(mobileKeys);

    final hostChannel = await EncryptedChannel.establish(
      localKeyPair: hostKeys,
      remotePublicKeyB64: mobilePub,
    );
    final mobileChannel = await EncryptedChannel.establish(
      localKeyPair: mobileKeys,
      remotePublicKeyB64: hostPub,
    );

    final frame = await hostChannel.encryptText(
      '{"method":"permission.respond"}',
    );
    final decrypted = await mobileChannel.decryptText(frame);
    expect(decrypted, '{"method":"permission.respond"}');

    final tampered = frame.replaceFirst('0', '1');
    await expectLater(mobileChannel.decryptText(tampered), throwsException);
  });
}
