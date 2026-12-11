import 'dart:io';

import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:core/io.dart';

/// The access token a Host on this computer wrote to its data folder
/// (`~/.codefusion/host_token`), for a desktop app that connects to it over
/// loopback and has no token saved. Without one the Host refuses the
/// connection, and a desktop has no pairing screen to get it from.
class LocalHostToken {
  const LocalHostToken._();

  /// The token, or `null` on a phone, for a Host on another computer, or
  /// when the file is missing or empty.
  static String? read(Uri hostUri, {PlatformEnv? platform}) {
    if (PlatformInfo.isMobile || !HostEndpointService.isLoopback(hostUri)) {
      return null;
    }
    final env = platform ?? PlatformEnv.current;
    final file = File(env.paths.join(env.dataDir, 'host_token'));
    try {
      final token = file.readAsStringSync().trim();
      return token.isEmpty ? null : token;
    } on FileSystemException {
      return null;
    }
  }
}
