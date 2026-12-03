import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:host_client/host_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists and normalizes the CodeFusion Host WebSocket URL so desktop and
/// mobile clients can connect to localhost or a reverse-tunneled domain.
///
/// The URL is not secret and lives in SharedPreferences. The access token
/// grants full control of the Host, so it lives only in the platform secure
/// store (Keychain on Apple platforms, Keystore-backed on Android).
class HostEndpointService {
  HostEndpointService({
    Future<SharedPreferences> Function()? prefsProvider,
    FlutterSecureStorage? secureStorage,
  }) : _prefsProvider = prefsProvider ?? SharedPreferences.getInstance,
       _secure = secureStorage ?? defaultSecureStorage;

  static const defaultUrl = 'ws://127.0.0.1:7420';
  static const _prefsKey = 'host_endpoint_url_v1';
  static const _tokenKey = 'host_access_token_v1';

  /// macOS uses the login Keychain rather than the data-protection Keychain,
  /// which would require a `keychain-access-groups` entitlement and a
  /// provisioning profile. Items are still encrypted by the Keychain.
  static const defaultSecureStorage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  final Future<SharedPreferences> Function() _prefsProvider;
  final FlutterSecureStorage _secure;

  /// Normalizes user input (`https://`, `http://`, or bare domain) into a
  /// WebSocket [Uri], or returns `null` if invalid or if it would send the
  /// session unencrypted to another machine (see
  /// [HostClient.isSecureTransport]).
  static Uri? parseWebSocketUri(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    var normalized = trimmed;
    if (normalized.startsWith('https://')) {
      normalized = 'wss://${normalized.substring(8)}';
    } else if (normalized.startsWith('http://')) {
      normalized = 'ws://${normalized.substring(7)}';
    } else if (!normalized.contains('://')) {
      normalized = 'wss://$normalized';
    }

    final uri = Uri.tryParse(normalized);
    if (uri == null ||
        (uri.scheme != 'ws' && uri.scheme != 'wss') ||
        uri.host.isEmpty ||
        !HostClient.isSecureTransport(uri)) {
      return null;
    }
    return uri;
  }

  /// Loads the persisted Host [Uri], falling back to [defaultUrl].
  Future<Uri> loadUri() async {
    final prefs = await _prefsProvider();
    final saved = prefs.getString(_prefsKey);
    return parseWebSocketUri(saved ?? '') ?? Uri.parse(defaultUrl);
  }

  /// Persists [uri] as the preferred Host endpoint.
  Future<void> saveUri(Uri uri) async {
    final prefs = await _prefsProvider();
    await prefs.setString(_prefsKey, uri.toString());
  }

  /// Loads the saved Host access token, or `null` if none was entered.
  ///
  /// A token left in SharedPreferences by an older build is moved into the
  /// secure store and erased from preferences.
  Future<String?> loadAccessToken() async {
    final prefs = await _prefsProvider();
    final legacy = prefs.getString(_tokenKey)?.trim();
    if (legacy != null) {
      if (legacy.isNotEmpty &&
          (await _secure.read(key: _tokenKey) ?? '').isEmpty) {
        await _secure.write(key: _tokenKey, value: legacy);
      }
      await prefs.remove(_tokenKey);
    }
    final token = (await _secure.read(key: _tokenKey))?.trim();
    return (token == null || token.isEmpty) ? null : token;
  }

  /// Persists the Host access token; a blank value clears it.
  Future<void> saveAccessToken(String? token) async {
    final trimmed = token?.trim() ?? '';
    if (trimmed.isEmpty) {
      await _secure.delete(key: _tokenKey);
    } else {
      await _secure.write(key: _tokenKey, value: trimmed);
    }
  }
}
