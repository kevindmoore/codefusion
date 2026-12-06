import 'dart:convert';
import 'dart:math';

/// Host and session ids: 16 random bytes, base64url without padding.
abstract final class RelayIds {
  static final _pattern = RegExp(r'^[A-Za-z0-9_-]{22}$');
  static final _rng = Random.secure();

  static bool isValid(String? id) => id != null && _pattern.hasMatch(id);

  static String newSessionId() {
    final bytes = List<int>.generate(16, (_) => _rng.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}
