/// How phones can reach a Host, from `remote.getInfo`.
class RemoteAccessInfo {
  const RemoteAccessInfo({
    required this.publicKey,
    required this.hostId,
    required this.lanEnabled,
    required this.lanPort,
    required this.lanListening,
    required this.lanAddresses,
    required this.relayStatus,
    this.lanError,
    this.relayUrl,
    this.relayError,
    this.phoneRelayUrl,
    this.tunnelEnabled = false,
    this.tunnelStatus = 'off',
    this.tunnelError,
    this.tunnelUrl,
  });

  /// Cloudflare quick tunnel: whether it is on, `off`/`starting`/
  /// `connected`/`offline`, and the `wss://` address phones use.
  final bool tunnelEnabled;
  final String tunnelStatus;
  final String? tunnelError;
  final String? tunnelUrl;

  /// The Host's public key (base64url); phones pin it from the QR code.
  final String publicKey;
  final String hostId;

  final bool lanEnabled;
  final int lanPort;
  final bool lanListening;
  final String? lanError;

  /// This Mac's addresses a phone on the same network could use.
  final List<String> lanAddresses;

  /// The relay base address the user entered, if any.
  final String? relayUrl;

  /// `off`, `connecting`, `connected` or `offline`.
  final String relayStatus;
  final String? relayError;

  /// The address phones use through the relay.
  final String? phoneRelayUrl;

  /// The address a phone on the same network should try first.
  Uri? get lanUri => lanListening && lanAddresses.isNotEmpty
      ? Uri(scheme: 'ws', host: lanAddresses.first, port: lanPort)
      : null;

  factory RemoteAccessInfo.fromJson(Map<String, Object?> json) =>
      RemoteAccessInfo(
        publicKey: json['publicKey'] as String,
        hostId: json['hostId'] as String,
        lanEnabled: json['lanEnabled'] == true,
        lanPort: json['lanPort'] as int,
        lanListening: json['lanListening'] == true,
        lanError: json['lanError'] as String?,
        lanAddresses: (json['lanAddresses'] as List? ?? const [])
            .cast<String>(),
        relayUrl: json['relayUrl'] as String?,
        relayStatus: json['relayStatus'] as String? ?? 'off',
        relayError: json['relayError'] as String?,
        phoneRelayUrl: json['phoneRelayUrl'] as String?,
        tunnelEnabled: json['tunnelEnabled'] == true,
        tunnelStatus: json['tunnelStatus'] as String? ?? 'off',
        tunnelError: json['tunnelError'] as String?,
        tunnelUrl: json['tunnelUrl'] as String?,
      );
}
