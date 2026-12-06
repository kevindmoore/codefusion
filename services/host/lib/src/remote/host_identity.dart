import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:connectivity/connectivity.dart';

/// The Host's long-term identity for phone connections.
///
/// [key] is the static key of the Noise handshake: its public half goes in
/// the Connect phone QR code, so a phone can tell the real Host from anything
/// in between. [hostId] names this Host on a relay.
///
/// Stored owner-only (`0600`) in `~/.codefusion/host_identity.json`.
/// Deleting the file makes a new identity, so every phone must scan again.
class HostIdentity {
  HostIdentity._(this.key, this.hostId);

  final NoiseKeyPair key;
  final String hostId;

  /// Base64url (no padding) of the public key, as carried in QR codes.
  String get publicKeyB64 => _b64(key.publicKey);

  /// Loads the identity from [file], creating it on first run. A `null` file
  /// gives an in-memory identity (tests).
  static Future<HostIdentity> loadOrCreate(File? file) async {
    if (file != null && file.existsSync()) {
      try {
        final json = (jsonDecode(await file.readAsString()) as Map)
            .cast<String, Object?>();
        final secret = base64Url.decode(
          base64Url.normalize(json['secretKey'] as String),
        );
        final hostId = json['hostId'] as String;
        if (_validId.hasMatch(hostId)) {
          return HostIdentity._(
            await NoiseKeyPair.fromSecretKey(secret),
            hostId,
          );
        }
      } catch (_) {
        // Unreadable: fall through and refuse to overwrite it silently.
      }
      throw FileSystemException(
        'Host identity file is unreadable; move it aside to create a new '
        'identity (phones will need to scan again)',
        file.path,
      );
    }

    final identity = HostIdentity._(await NoiseKeyPair.generate(), _newId());
    if (file != null) await identity._save(file);
    return identity;
  }

  static final _validId = RegExp(r'^[A-Za-z0-9_-]{22}$');

  static String _newId() {
    final rng = Random.secure();
    return _b64(List<int>.generate(16, (_) => rng.nextInt(256)));
  }

  static String _b64(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  Future<void> _save(File file) async {
    await file.parent.create(recursive: true);
    // Restrict permissions before the private key is written.
    await file.create();
    if (!Platform.isWindows) {
      final result = await Process.run('chmod', [
        '600',
        file.path,
      ], runInShell: false);
      if (result.exitCode != 0) {
        throw FileSystemException('chmod 600 failed', file.path);
      }
    }
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'version': 1,
        'hostId': hostId,
        'publicKey': publicKeyB64,
        'secretKey': _b64(key.secretKey),
      }),
      flush: true,
    );
  }
}
