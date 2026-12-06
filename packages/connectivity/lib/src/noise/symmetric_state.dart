import 'dart:convert';
import 'dart:typed_data';

import 'package:connectivity/src/noise/cipher_state.dart';
import 'package:connectivity/src/noise/noise_crypto.dart';

/// Noise spec §5.2 SymmetricState for SHA-256 (HASHLEN 32).
class SymmetricState {
  SymmetricState(String protocolName) {
    final name = utf8.encode(protocolName);
    if (name.length <= noiseHashLength) {
      _h = Uint8List(noiseHashLength)..setAll(0, name);
    } else {
      _h = noiseHash(name);
    }
    _ck = Uint8List.fromList(_h);
  }

  final cipher = CipherState();
  late Uint8List _ck;
  late Uint8List _h;

  void mixKey(List<int> inputKeyMaterial) {
    final (ck, tempK) = noiseHkdf2(_ck, inputKeyMaterial);
    _ck = ck;
    cipher.initializeKey(tempK);
  }

  void mixHash(List<int> data) {
    _h = noiseHash([..._h, ...data]);
  }

  Uint8List get handshakeHash => Uint8List.fromList(_h);

  Uint8List encryptAndHash(List<int> plaintext) {
    final ciphertext = cipher.encryptWithAd(_h, plaintext);
    mixHash(ciphertext);
    return ciphertext;
  }

  Uint8List decryptAndHash(List<int> ciphertext) {
    final plaintext = cipher.decryptWithAd(_h, ciphertext);
    mixHash(ciphertext);
    return plaintext;
  }

  /// Derives the two transport cipher states and wipes the chaining key.
  /// The first encrypts initiator to responder, the second the reverse.
  (CipherState, CipherState) split() {
    final (k1, k2) = noiseHkdf2(_ck, const []);
    final c1 = CipherState()..initializeKey(k1);
    final c2 = CipherState()..initializeKey(k2);
    _ck.fillRange(0, _ck.length, 0);
    cipher.destroy();
    return (c1, c2);
  }
}
