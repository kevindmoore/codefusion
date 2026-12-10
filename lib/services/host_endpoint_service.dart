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
  static const _phoneKey = 'host_phone_address_v1';
  static const _hostKeyKey = 'host_public_key_v1';
  static const _altKey = 'host_alternate_urls_v1';
  static const _demoKey = 'demo_mode_v1';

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
  /// [HostClient.isSecureTransport]). With [encrypted] (the connection is
  /// end-to-end encrypted to a pinned Host key) a `ws://` address on the
  /// local network is allowed too.
  static Uri? parseWebSocketUri(String raw, {bool encrypted = false}) {
    // Phone keyboards insert spaces after dots and capitalize the first
    // letter ("Https://"), so drop all whitespace and match schemes
    // case-insensitively. Whitespace is never valid in a Host URL.
    final trimmed = raw.replaceAll(RegExp(r'\s'), '');
    if (trimmed.isEmpty) return null;

    var normalized = trimmed;
    final lower = normalized.toLowerCase();
    if (lower.startsWith('https://')) {
      normalized = 'wss://${normalized.substring(8)}';
    } else if (lower.startsWith('http://')) {
      normalized = 'ws://${normalized.substring(7)}';
    } else if (!normalized.contains('://')) {
      normalized = 'wss://$normalized';
    }

    final uri = Uri.tryParse(normalized);
    if (uri == null ||
        (uri.scheme != 'ws' && uri.scheme != 'wss') ||
        uri.host.isEmpty ||
        (!encrypted && !HostClient.isSecureTransport(uri))) {
      return null;
    }
    return uri;
  }

  /// True when [uri] points at this device itself. A phone can never reach
  /// its Mac that way (outside `adb reverse` in development), so a phone
  /// still on such an address has not been paired yet.
  static bool isLoopback(Uri uri) {
    final host = uri.host.toLowerCase();
    return host == 'localhost' ||
        host == '::1' ||
        host == '[::1]' ||
        RegExp(r'^127(\.\d{1,3}){3}$').hasMatch(host);
  }

  /// Forgets the paired Host: address, fallbacks, Host key and token. The
  /// next launch starts at [defaultUrl] (unpaired, on a phone).
  Future<void> clearEndpoint() async {
    final prefs = await _prefsProvider();
    await prefs.remove(_prefsKey);
    await prefs.remove(_hostKeyKey);
    await prefs.remove(_altKey);
    await saveAccessToken(null);
  }

  /// Whether the app was showing the demo, so it opens there again.
  Future<bool> loadDemoMode() async =>
      (await _prefsProvider()).getBool(_demoKey) ?? false;

  Future<void> saveDemoMode(bool on) async {
    final prefs = await _prefsProvider();
    on ? await prefs.setBool(_demoKey, true) : await prefs.remove(_demoKey);
  }

  /// Loads the persisted Host [Uri], falling back to [defaultUrl].
  Future<Uri> loadUri() async {
    final prefs = await _prefsProvider();
    final saved = prefs.getString(_prefsKey);
    final encrypted = prefs.getString(_hostKeyKey) != null;
    return parseWebSocketUri(saved ?? '', encrypted: encrypted) ??
        Uri.parse(defaultUrl);
  }

  /// The Host public key scanned from its QR code; `null` when the
  /// connection is not end-to-end encrypted (this Mac, or a VPS tunnel).
  /// A public key is not secret, so it lives in preferences.
  Future<String?> loadHostKey() async =>
      (await _prefsProvider()).getString(_hostKeyKey);

  /// Addresses tried after the main one, such as a relay.
  Future<List<Uri>> loadAlternateUris() async {
    final prefs = await _prefsProvider();
    final encrypted = prefs.getString(_hostKeyKey) != null;
    return [
      for (final raw in prefs.getStringList(_altKey) ?? const <String>[])
        ?parseWebSocketUri(raw, encrypted: encrypted),
    ];
  }

  /// Saves how to reach the Host from a scanned code. A `null` [hostKey]
  /// (a typed address) also clears the alternate addresses.
  Future<void> saveEndpoint({
    required Uri uri,
    String? hostKey,
    List<Uri> alternates = const [],
  }) async {
    final prefs = await _prefsProvider();
    await prefs.setString(_prefsKey, uri.toString());
    if (hostKey == null) {
      await prefs.remove(_hostKeyKey);
      await prefs.remove(_altKey);
    } else {
      await prefs.setString(_hostKeyKey, hostKey);
      await prefs.setStringList(_altKey, [
        for (final a in alternates) a.toString(),
      ]);
    }
  }

  /// Replaces the saved fallback addresses, keeping the main one and the
  /// Host key (used when a moved tunnel is found again).
  Future<void> saveAlternateUris(List<Uri> alternates) async {
    final prefs = await _prefsProvider();
    await prefs.setStringList(_altKey, [for (final a in alternates) '$a']);
  }

  /// Persists [uri] as the preferred Host endpoint.
  Future<void> saveUri(Uri uri) async {
    final prefs = await _prefsProvider();
    await prefs.setString(_prefsKey, uri.toString());
  }

  /// The public `wss://` address phones use to reach this Host (for example
  /// a reverse tunnel). It differs from [loadUri], which is how this app
  /// reaches the Host. Empty until the user enters one.
  Future<String> loadPhoneAddress() async {
    final prefs = await _prefsProvider();
    return prefs.getString(_phoneKey) ?? '';
  }

  Future<void> savePhoneAddress(String address) async {
    final prefs = await _prefsProvider();
    await prefs.setString(_phoneKey, address.trim());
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
