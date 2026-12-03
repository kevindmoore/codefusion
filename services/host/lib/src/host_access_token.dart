import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Loads or creates the shared secret that every WebSocket client must
/// present before the Host serves any request.
///
/// The token is stored owner-only (`0600`) so other local users cannot read
/// it. An explicit override (for example `CODEFUSION_HOST_TOKEN`) wins over
/// the file and is never written to disk.
abstract final class HostAccessToken {
  static const _minLength = 16;

  static Future<String> loadOrCreate(File file, {String? override}) async {
    final fromEnv = override?.trim();
    if (fromEnv != null && fromEnv.isNotEmpty) {
      if (fromEnv.length < _minLength) {
        throw ArgumentError(
          'Host access token override must be at least $_minLength characters',
        );
      }
      return fromEnv;
    }

    if (file.existsSync()) {
      final existing = (await file.readAsString()).trim();
      if (existing.length >= _minLength) return existing;
    }

    final token = generate();
    // Restrict permissions before the secret is written, so the token is
    // never readable by other users even briefly.
    await file.create(recursive: true);
    if (!Platform.isWindows) {
      final result = await Process.run('chmod', [
        '600',
        file.path,
      ], runInShell: false);
      if (result.exitCode != 0) {
        throw FileSystemException('chmod 600 failed', file.path);
      }
    }
    await file.writeAsString('$token\n', flush: true);
    return token;
  }

  /// 32 random bytes from a CSPRNG, base64url without padding (43 chars).
  static String generate() {
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  /// Compares in time independent of where the strings first differ.
  static bool matches(String expected, Object? provided) {
    if (provided is! String) return false;
    final a = utf8.encode(expected);
    final b = utf8.encode(provided);
    var diff = a.length ^ b.length;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ (i < b.length ? b[i] : 0);
    }
    return diff == 0;
  }
}
