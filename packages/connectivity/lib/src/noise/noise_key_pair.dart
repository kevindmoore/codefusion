import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

/// An X25519 key pair as raw bytes, for Noise static and ephemeral keys.
class NoiseKeyPair {
  NoiseKeyPair._(this.secretKey, this.publicKey);

  /// Clamped 32-byte private scalar. Never leaves the machine that made it.
  final Uint8List secretKey;
  final Uint8List publicKey;

  /// A fresh key pair from the platform's secure random source.
  static Future<NoiseKeyPair> generate() {
    final rng = Random.secure();
    return fromSecretKey(List<int>.generate(32, (_) => rng.nextInt(256)));
  }

  /// Rebuilds a key pair from a stored private key.
  static Future<NoiseKeyPair> fromSecretKey(List<int> secretKey) async {
    if (secretKey.length != 32) {
      throw ArgumentError('X25519 private key must be 32 bytes');
    }
    final pair = await const DartX25519().newKeyPairFromSeed(
      secretKey,
    ) as SimpleKeyPairData;
    return NoiseKeyPair._(
      Uint8List.fromList(pair.bytes),
      Uint8List.fromList(pair.publicKey.bytes),
    );
  }

  /// Best-effort wipe of the private key once it is no longer needed.
  void destroy() => secretKey.fillRange(0, secretKey.length, 0);
}
