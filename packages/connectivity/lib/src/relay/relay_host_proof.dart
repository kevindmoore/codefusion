import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:connectivity/src/noise/noise_crypto.dart';
import 'package:connectivity/src/noise/noise_key_pair.dart';
import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

/// How a Host proves to a relay that it owns its relay id.
///
/// A Host's relay id is derived from its public key ([hostIdFor]), so the
/// id can't be claimed with some other key. When the Host registers, the
/// relay sends a fresh X25519 key and nonce ([newChallenge]); the Host
/// answers with an HMAC keyed by the X25519 result of its private key and
/// the relay's key ([respond]). Only the holder of the Host's private key
/// can produce it, and the relay checks it with [verify]. The proof is tied
/// to one relay key, one nonce and one id, so it can't be replayed.
abstract final class RelayHostProof {
  static const _idLabel = 'codefusion-relay-host-id-v1';
  static const _proofLabel = 'codefusion-relay-host-proof-v1';

  /// Bytes in a challenge nonce.
  static const nonceLength = 32;

  static const _hmac = DartHmac(DartSha256());

  /// The relay id for [publicKey]: the first 16 bytes of
  /// SHA-256(label || key), base64url without padding (22 characters).
  static String hostIdFor(List<int> publicKey) {
    final digest = noiseHash([...utf8.encode(_idLabel), ...publicKey]);
    return encode(digest.sublist(0, 16));
  }

  /// Base64url without padding, as used for ids and keys on the relay.
  static String encode(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  /// Decodes base64url text to exactly [length] bytes, or `null`.
  static Uint8List? decode(String? text, {int length = noiseDhLength}) {
    if (text == null || text.length > 64) return null;
    try {
      final bytes = base64Url.decode(base64Url.normalize(text.trim()));
      return bytes.length == length ? bytes : null;
    } on FormatException {
      return null;
    }
  }

  /// A fresh relay key and nonce for one registration.
  static Future<({NoiseKeyPair key, Uint8List nonce})> newChallenge() async {
    final rng = Random.secure();
    final nonce = Uint8List.fromList(
      List<int>.generate(nonceLength, (_) => rng.nextInt(256)),
    );
    return (key: await NoiseKeyPair.generate(), nonce: nonce);
  }

  /// The Host's answer to a challenge, base64url.
  static String respond({
    required NoiseKeyPair hostKey,
    required String hostId,
    required List<int> relayPublicKey,
    required List<int> nonce,
  }) {
    final shared = noiseDh(
      localSecret: hostKey.secretKey,
      localPublic: hostKey.publicKey,
      remotePublic: relayPublicKey,
    );
    return encode(
      _mac(shared, hostId, nonce, relayPublicKey, hostKey.publicKey),
    );
  }

  /// Whether [proof] answers the challenge made with [relayKey] and [nonce]
  /// for the Host key [hostPublicKey] and [hostId]. Never throws.
  static bool verify({
    required NoiseKeyPair relayKey,
    required List<int> hostPublicKey,
    required String hostId,
    required List<int> nonce,
    required String? proof,
  }) {
    final given = decode(proof, length: 32);
    if (given == null || hostIdFor(hostPublicKey) != hostId) return false;
    final Uint8List shared;
    try {
      shared = noiseDh(
        localSecret: relayKey.secretKey,
        localPublic: relayKey.publicKey,
        remotePublic: hostPublicKey,
      );
    } on Object {
      return false;
    }
    final expected = _mac(
      shared,
      hostId,
      nonce,
      relayKey.publicKey,
      hostPublicKey,
    );
    var diff = 0;
    for (var i = 0; i < expected.length; i++) {
      diff |= expected[i] ^ given[i];
    }
    return diff == 0;
  }

  static Uint8List _mac(
    List<int> shared,
    String hostId,
    List<int> nonce,
    List<int> relayPublicKey,
    List<int> hostPublicKey,
  ) {
    final data = [
      ...utf8.encode(_proofLabel),
      0,
      ...utf8.encode(hostId),
      0,
      ...nonce,
      ...relayPublicKey,
      ...hostPublicKey,
    ];
    final mac = _hmac.calculateMacSync(
      data,
      secretKeyData: SecretKeyData(shared),
      nonce: const [],
    );
    shared.fillRange(0, shared.length, 0);
    return Uint8List.fromList(mac.bytes);
  }
}
