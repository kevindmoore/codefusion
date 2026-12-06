import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:host_client/host_client.dart';

/// The text inside the "Connect phone" QR code:
/// `codefusion://connect?url=<address>&alt=<address>&key=<host key>&token=<token>`.
///
/// `key` is the Host's public key. With it, the phone encrypts end to end to
/// that exact Mac, so `url` may be a plain `ws://` address on the Wi-Fi and
/// `alt` (tried when `url` is unreachable) may go through a relay. Without
/// it, the address must be `wss://` (a VPS tunnel, for example).
///
/// It carries the Host's access token, so the QR is shown only on the Host
/// Mac's own screen and only on request.
class ConnectLink {
  const ConnectLink({
    required this.uri,
    this.token,
    this.hostKey,
    this.alternates = const [],
  });

  final Uri uri;
  final String? token;
  final String? hostKey;
  final List<Uri> alternates;

  static const scheme = 'codefusion';
  static const host = 'connect';

  String encode() => Uri(
    scheme: scheme,
    host: host,
    queryParameters: {
      'url': uri.toString(),
      if (alternates.isNotEmpty) 'alt': [for (final a in alternates) '$a'],
      'key': ?hostKey,
      if (token != null && token!.isNotEmpty) 'token': token!,
    },
  ).toString();

  /// Reads a scanned code. Returns null when it is not a CodeFusion link,
  /// its Host key is malformed, or its address would send the session over
  /// an unencrypted connection to another machine.
  static ConnectLink? tryParse(String raw) {
    final link = Uri.tryParse(raw.trim());
    if (link == null || link.scheme != scheme || link.host != host) {
      return null;
    }
    final key = link.queryParameters['key']?.trim();
    if (key != null) {
      try {
        HostChannelOpener.decodeHostKey(key);
      } on FormatException {
        return null;
      }
    }
    final encrypted = key != null;
    final url = link.queryParameters['url'];
    if (url == null) return null;
    final uri = HostEndpointService.parseWebSocketUri(
      url,
      encrypted: encrypted,
    );
    if (uri == null) return null;
    final token = link.queryParameters['token']?.trim();
    return ConnectLink(
      uri: uri,
      token: (token == null || token.isEmpty) ? null : token,
      hostKey: key,
      alternates: [
        for (final a in link.queryParametersAll['alt'] ?? const <String>[])
          ?HostEndpointService.parseWebSocketUri(a, encrypted: encrypted),
      ],
    );
  }
}
