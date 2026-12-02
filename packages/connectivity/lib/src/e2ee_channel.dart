import 'dart:convert';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:cryptography/cryptography.dart';

class PairingCodec {
  static String encodeOfferFragment(PairingOffer offer) {
    final jsonBytes = utf8.encode(jsonEncode(offer.toJson()));
    return 'codefusion://pair#offer=${base64UrlEncode(jsonBytes)}';
  }

  static PairingOffer decodeOfferFragment(String uriString) {
    final uri = Uri.parse(uriString);
    final fragment = uri.fragment;
    if (!fragment.startsWith('offer=')) {
      throw const FormatException('Missing #offer= fragment');
    }
    final b64 = fragment.substring('offer='.length);
    final decoded = utf8.decode(base64Url.decode(b64));
    final jsonMap = (jsonDecode(decoded) as Map).cast<String, Object?>();
    return PairingOffer.fromJson(jsonMap);
  }
}

class EncryptedChannel {
  EncryptedChannel._(this._secretKey);

  final SecretKey _secretKey;
  final _cipher = Chacha20.poly1305Aead();
  int _txCounter = 0;

  static Future<SimpleKeyPair> generateIdentityKeyPair() {
    return X25519().newKeyPair();
  }

  static Future<String> extractPublicKeyBase64(SimpleKeyPair keyPair) async {
    final pub = await keyPair.extractPublicKey();
    return base64Encode(pub.bytes);
  }

  static Future<EncryptedChannel> establish({
    required SimpleKeyPair localKeyPair,
    required String remotePublicKeyB64,
  }) async {
    final remotePub = SimplePublicKey(
      base64Decode(remotePublicKeyB64),
      type: KeyPairType.x25519,
    );
    final sharedSecret = await X25519().sharedSecretKey(
      keyPair: localKeyPair,
      remotePublicKey: remotePub,
    );
    final derived = await Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
      secretKey: sharedSecret,
      nonce: utf8.encode('codefusion-e2ee-v1'),
    );
    return EncryptedChannel._(derived);
  }

  Future<String> encryptText(String plaintext) async {
    final counter = _txCounter++;
    final nonce = _nonceForCounter(counter);
    final box = await _cipher.encrypt(
      utf8.encode(plaintext),
      secretKey: _secretKey,
      nonce: nonce,
    );
    return jsonEncode({
      'c': counter,
      'ct': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    });
  }

  Future<String> decryptText(String encodedFrame) async {
    final map = (jsonDecode(encodedFrame) as Map).cast<String, Object?>();
    final counter = map['c'] as int;
    final ct = base64Decode(map['ct'] as String);
    final mac = Mac(base64Decode(map['mac'] as String));
    final box = SecretBox(ct, nonce: _nonceForCounter(counter), mac: mac);
    final clear = await _cipher.decrypt(box, secretKey: _secretKey);
    return utf8.decode(clear);
  }

  List<int> _nonceForCounter(int counter) {
    final data = ByteData(12)..setUint64(4, counter);
    return data.buffer.asUint8List();
  }
}
