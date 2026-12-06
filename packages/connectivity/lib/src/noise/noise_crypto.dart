import 'dart:typed_data';

import 'package:connectivity/src/noise/noise_protocol_error.dart';
import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

// Synchronous primitives for Noise_*_25519_ChaChaPoly_SHA256.
//
// The pure-Dart implementations are used on purpose: they compute the same
// bytes on every platform, and being synchronous means a record's nonce is
// taken and used without an `await` in between, so two sends can never share
// a nonce or reach the wire out of order.

const noiseDhLength = 32;
const noiseHashLength = 32;
const noiseTagLength = 16;

/// Noise reserves the top nonce; this stops well before it, at a value that
/// is also exact on platforms where `int` is a 53-bit double.
const noiseMaxNonce = 0x1FFFFFFFFFFFFF;

const _x25519 = DartX25519();
const _sha256 = DartSha256();
const _hmac = DartHmac(DartSha256());
const _aead = DartChacha20.poly1305Aead();

Uint8List noiseHash(List<int> data) =>
    Uint8List.fromList(_sha256.hashSync(data).bytes);

Uint8List _hmacSha256(List<int> key, List<int> data) => Uint8List.fromList(
  _hmac
      .calculateMacSync(
        data,
        secretKeyData: SecretKeyData(key),
        nonce: const [],
      )
      .bytes,
);

/// Noise spec §4.3 HKDF with two outputs.
(Uint8List, Uint8List) noiseHkdf2(
  List<int> chainingKey,
  List<int> inputKeyMaterial,
) {
  final tempKey = _hmacSha256(chainingKey, inputKeyMaterial);
  final output1 = _hmacSha256(tempKey, const [0x01]);
  final output2 = _hmacSha256(tempKey, [...output1, 0x02]);
  tempKey.fillRange(0, tempKey.length, 0);
  return (output1, output2);
}

/// X25519 between a local key pair and a remote public key. An all-zero
/// result means the remote key is a low-order point and is rejected.
Uint8List noiseDh({
  required List<int> localSecret,
  required List<int> localPublic,
  required List<int> remotePublic,
}) {
  if (remotePublic.length != noiseDhLength) {
    throw const NoiseProtocolError('invalid DH public key');
  }
  final SecretKey shared;
  try {
    shared = _x25519.sharedSecretSync(
      keyPairData: SimpleKeyPairData(
        localSecret,
        publicKey: SimplePublicKey(localPublic, type: KeyPairType.x25519),
        type: KeyPairType.x25519,
      ),
      remotePublicKey: SimplePublicKey(remotePublic, type: KeyPairType.x25519),
    );
  } on ArgumentError {
    throw const NoiseProtocolError('invalid DH public key');
  }
  final bytes = Uint8List.fromList((shared as SecretKeyData).bytes);
  var acc = 0;
  for (final b in bytes) {
    acc |= b;
  }
  if (acc == 0) throw const NoiseProtocolError('invalid DH public key');
  return bytes;
}

/// ChaCha20-Poly1305 encryption; returns ciphertext followed by the tag.
Uint8List noiseEncrypt(
  List<int> key,
  int nonce,
  List<int> ad,
  List<int> plaintext,
) {
  final box = _aead.encryptSync(
    plaintext,
    secretKey: SecretKeyData(key),
    nonce: _nonceBytes(nonce),
    aad: ad,
  );
  final out = Uint8List(box.cipherText.length + noiseTagLength)
    ..setAll(0, box.cipherText)
    ..setAll(box.cipherText.length, box.mac.bytes);
  return out;
}

/// Reverses [noiseEncrypt]; throws [NoiseProtocolError] when the tag fails.
Uint8List noiseDecrypt(
  List<int> key,
  int nonce,
  List<int> ad,
  List<int> ciphertext,
) {
  if (ciphertext.length < noiseTagLength) {
    throw const NoiseProtocolError('ciphertext too short');
  }
  final split = ciphertext.length - noiseTagLength;
  try {
    return Uint8List.fromList(
      _aead.decryptSync(
        SecretBox(
          ciphertext.sublist(0, split),
          nonce: _nonceBytes(nonce),
          mac: Mac(ciphertext.sublist(split)),
        ),
        secretKey: SecretKeyData(key),
        aad: ad,
      ),
    );
  } on SecretBoxAuthenticationError {
    throw const NoiseProtocolError('authentication failed');
  }
}

/// Noise §5.1 ChaChaPoly nonce: 4 zero bytes, then the 64-bit counter
/// little-endian. Written as two 32-bit halves so it also works on the web.
Uint8List _nonceBytes(int n) {
  final data = ByteData(12)
    ..setUint32(4, n & 0xFFFFFFFF, Endian.little)
    ..setUint32(8, n ~/ 0x100000000, Endian.little);
  return data.buffer.asUint8List();
}
