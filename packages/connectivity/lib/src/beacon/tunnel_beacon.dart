import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

/// The current tunnel address of a Host, sealed so only its paired phones
/// can read it.
///
/// A free tunnel gets a new address each time it starts. The Host posts the
/// new one, sealed with a key derived from the Host access token, to a
/// public message board under a topic also derived from the token. A paired
/// phone already holds the token, so it can find and open the post; the
/// board sees only a random-looking topic and ciphertext.
///
/// The address is a hint, not a credential: the phone still has to complete
/// the Noise handshake with the Host's pinned key and present the token, so
/// a forged post can't stand in for the Host.
class TunnelBeacon {
  const TunnelBeacon._();

  static const _version = 1;
  static const _nonceLength = 12;
  static const _tagLength = 16;
  static const _aead = DartChacha20.poly1305Aead();
  static const _sha256 = DartSha256();

  /// Message-board topic for [secret]: 40 hex characters, which fits the
  /// usual topic limit (`[A-Za-z0-9_-]{1,64}`) and reveals nothing.
  static String topic(String secret) =>
      'cf${_hex(_derive('topic', secret)).substring(0, 38)}';

  /// Seals [address] (a `wss://` URL) with the time it was published.
  static String seal(Uri address, String secret, {DateTime? at}) {
    final nonce = Uint8List(_nonceLength);
    final random = Random.secure();
    for (var i = 0; i < nonce.length; i++) {
      nonce[i] = random.nextInt(256);
    }
    final plain = utf8.encode(
      jsonEncode({
        'u': address.toString(),
        't': (at ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000,
      }),
    );
    final box = _aead.encryptSync(
      plain,
      secretKey: SecretKeyData(_derive('key', secret)),
      nonce: nonce,
      aad: utf8.encode(topic(secret)),
    );
    return base64Url.encode([
      _version,
      ...nonce,
      ...box.cipherText,
      ...box.mac.bytes,
    ]);
  }

  /// Opens a post made by [seal], or returns `null` when it was not sealed
  /// with [secret], was altered, or does not hold a `wss://` address.
  static ({Uri address, DateTime publishedAt})? open(
    String sealed,
    String secret,
  ) {
    final List<int> bytes;
    try {
      bytes = base64Url.decode(base64Url.normalize(sealed.trim()));
    } on FormatException {
      return null;
    }
    if (bytes.length < 1 + _nonceLength + _tagLength || bytes[0] != _version) {
      return null;
    }
    final nonce = bytes.sublist(1, 1 + _nonceLength);
    final cipher = bytes.sublist(1 + _nonceLength, bytes.length - _tagLength);
    final tag = bytes.sublist(bytes.length - _tagLength);
    try {
      final plain = _aead.decryptSync(
        SecretBox(cipher, nonce: nonce, mac: Mac(tag)),
        secretKey: SecretKeyData(_derive('key', secret)),
        aad: utf8.encode(topic(secret)),
      );
      final json = jsonDecode(utf8.decode(plain));
      if (json is! Map) return null;
      final address = Uri.tryParse('${json['u']}');
      final t = json['t'];
      if (address == null ||
          address.scheme != 'wss' ||
          address.host.isEmpty ||
          t is! int) {
        return null;
      }
      return (
        address: address,
        publishedAt: DateTime.fromMillisecondsSinceEpoch(t * 1000),
      );
    } on SecretBoxAuthenticationError {
      return null;
    } on FormatException {
      return null;
    }
  }

  static List<int> _derive(String label, String secret) =>
      _sha256.hashSync(utf8.encode('codefusion-beacon/1|$label|$secret')).bytes;

  static String _hex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}
