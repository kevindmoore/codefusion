import 'dart:convert';
import 'dart:io';

/// Which phone access paths the user turned on, kept in
/// `~/.codefusion/remote.json`. Everything is off until the user enables it.
class RemoteConfig {
  const RemoteConfig({
    this.lanEnabled = false,
    this.lanPort = defaultLanPort,
    this.relayUrl,
    this.tunnelEnabled = false,
  });

  static const defaultLanPort = 7421;

  /// Run a Cloudflare quick tunnel to the phone listener.
  final bool tunnelEnabled;

  /// Listen on this Mac's network addresses for encrypted phone sessions.
  final bool lanEnabled;
  final int lanPort;

  /// Base address of a relay (`https://relay.example.com`); `null` is off.
  final String? relayUrl;

  RemoteConfig copyWith({
    bool? lanEnabled,
    int? lanPort,
    String? relayUrl,
    bool? tunnelEnabled,
  }) => RemoteConfig(
    lanEnabled: lanEnabled ?? this.lanEnabled,
    lanPort: lanPort ?? this.lanPort,
    relayUrl: relayUrl ?? this.relayUrl,
    tunnelEnabled: tunnelEnabled ?? this.tunnelEnabled,
  );

  RemoteConfig withoutRelay() => RemoteConfig(
    lanEnabled: lanEnabled,
    lanPort: lanPort,
    tunnelEnabled: tunnelEnabled,
  );

  Map<String, Object?> toJson() => {
    'lanEnabled': lanEnabled,
    'lanPort': lanPort,
    'relayUrl': ?relayUrl,
    'tunnelEnabled': tunnelEnabled,
  };

  factory RemoteConfig.fromJson(Map<String, Object?> json) => RemoteConfig(
    lanEnabled: json['lanEnabled'] == true,
    lanPort: (json['lanPort'] as int?) ?? defaultLanPort,
    relayUrl: json['relayUrl'] as String?,
    tunnelEnabled: json['tunnelEnabled'] == true,
  );

  /// Reads [file]; a missing or unreadable file gives the defaults.
  static Future<RemoteConfig> load(File? file) async {
    if (file == null || !file.existsSync()) return const RemoteConfig();
    try {
      return RemoteConfig.fromJson(
        (jsonDecode(await file.readAsString()) as Map).cast<String, Object?>(),
      );
    } catch (_) {
      return const RemoteConfig();
    }
  }

  Future<void> save(File? file) async {
    if (file == null) return;
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(toJson()),
    );
  }
}
