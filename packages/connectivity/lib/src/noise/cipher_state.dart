import 'dart:typed_data';

import 'package:connectivity/src/noise/noise_crypto.dart';
import 'package:connectivity/src/noise/noise_protocol_error.dart';

/// Noise spec §5.1 CipherState for ChaChaPoly.
///
/// Each direction of a session has its own CipherState, so the two sides
/// never encrypt under the same key and nonce. A receiver advances its
/// counter only after a message authenticates, so a replayed, dropped or
/// reordered message fails instead of being accepted.
class CipherState {
  Uint8List? _k;
  int _n = 0;
  bool _destroyed = false;

  /// [nonce] other than 0 is for tests that reach the nonce limit.
  void initializeKey(Uint8List? key, {int nonce = 0}) {
    _k = key;
    _n = nonce;
  }

  bool get hasKey => _k != null;

  /// The nonce the next message will use.
  int get nonce => _n;

  /// Encrypts with the next nonce. Before a key is set (early handshake),
  /// returns the plaintext unchanged, as the spec requires.
  Uint8List encryptWithAd(List<int> ad, List<int> plaintext) {
    _checkUsable();
    final k = _k;
    if (k == null) return Uint8List.fromList(plaintext);
    final ciphertext = noiseEncrypt(k, _n, ad, plaintext);
    _n += 1;
    return ciphertext;
  }

  Uint8List decryptWithAd(List<int> ad, List<int> ciphertext) {
    _checkUsable();
    final k = _k;
    if (k == null) return Uint8List.fromList(ciphertext);
    final plaintext = noiseDecrypt(k, _n, ad, ciphertext);
    _n += 1;
    return plaintext;
  }

  /// Wipes the key. Unlike an unkeyed state, a destroyed one refuses to
  /// encrypt, so nothing can be sent in clear after a session closes.
  void destroy() {
    _k?.fillRange(0, _k!.length, 0);
    _k = null;
    _destroyed = true;
  }

  void _checkUsable() {
    if (_destroyed) throw const NoiseProtocolError('cipher state destroyed');
    if (_n >= noiseMaxNonce) throw const NoiseProtocolError('nonce exhausted');
  }
}
