import 'dart:io';

import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/remote/host_identity.dart';
import 'package:codefusion_host/src/remote/lan_listener.dart';
import 'package:codefusion_host/src/remote/relay_connector.dart';
import 'package:codefusion_host/src/remote/remote_config.dart';
import 'package:codefusion_host/src/remote/tunnel_beacon_publisher.dart';
import 'package:codefusion_host/src/remote/tunnel_connector.dart';
import 'package:connectivity/connectivity.dart';
import 'package:core/core.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Phone access to this Host: the same-network listener and the relay
/// connection, both end-to-end encrypted with the Host [identity].
///
/// Every session they accept is handed to [attach] and then goes through
/// the same access-token check as a local connection.
class HostRemoteHandler {
  HostRemoteHandler({
    required this.identity,
    required this.configFile,
    required this.attach,
    required this.log,
    InternetAddress? lanAddress,
    Future<List<String>> Function()? lanAddresses,
    this.tunnelExecutable,
    String? accessToken,
    BeaconBoard? beaconBoard,
  }) : _beacon = accessToken == null || accessToken.isEmpty
           ? null
           : TunnelBeaconPublisher(
               secret: accessToken,
               board: beaconBoard ?? BeaconBoard(),
               log: log,
             ),
       _lanAddresses = lanAddresses ?? LanListener.phoneReachableAddresses,
       lan = LanListener(
         hostKey: identity.key,
         onClient: attach,
         log: log,
         address: lanAddress,
       );

  static const methods = {
    HostMethods.remoteGetInfo,
    HostMethods.remoteConfigure,
  };

  final HostIdentity identity;
  final File? configFile;
  final void Function(WebSocketChannel channel) attach;
  final HostLog log;
  final LanListener lan;
  final Future<List<String>> Function() _lanAddresses;

  /// Path to `cloudflared`; found automatically when null (tests set it).
  final String? tunnelExecutable;

  /// Posts each new tunnel address for paired phones; `null` without an
  /// access token, since phones derive the post's key from it.
  final TunnelBeaconPublisher? _beacon;

  RemoteConfig _config = const RemoteConfig();
  RelayConnector? _relay;
  TunnelConnector? _tunnel;
  String? _lanError;

  Future<void> start() async {
    _config = await RemoteConfig.load(configFile);
    await _applyLan();
    await _applyRelay();
    await _applyTunnel();
  }

  Future<void> stop() async {
    _beacon?.stop();
    await _tunnel?.stop();
    _tunnel = null;
    await lan.stop();
    await _relay?.stop();
    _relay = null;
  }

  Future<Map<String, Object?>> handle(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.remoteGetInfo:
        return info();
      case HostMethods.remoteConfigure:
        return _configure(payload);
      default:
        throw UnsupportedError('Unknown method: $method');
    }
  }

  Future<Map<String, Object?>> _configure(Map<String, Object?> payload) async {
    var next = _config;
    if (payload.containsKey('lanEnabled')) {
      next = next.copyWith(lanEnabled: payload['lanEnabled'] == true);
    }
    final port = payload['lanPort'];
    if (port != null) {
      if (port is! int || port < 1024 || port > 65535) {
        throw ArgumentError('Phone port must be 1024–65535');
      }
      next = next.copyWith(lanPort: port);
    }
    if (payload.containsKey('relayUrl')) {
      final raw = (payload['relayUrl'] as String?)?.trim() ?? '';
      if (raw.isEmpty) {
        next = next.withoutRelay();
      } else if (RelayConnector.parseBase(raw) == null) {
        throw ArgumentError(
          'Relay address must look like https://relay.example.com',
        );
      } else {
        next = next.copyWith(relayUrl: raw);
      }
    }
    if (payload.containsKey('tunnelEnabled')) {
      next = next.copyWith(tunnelEnabled: payload['tunnelEnabled'] == true);
    }
    final lanChanged =
        next.lanEnabled != _config.lanEnabled ||
        next.tunnelEnabled != _config.tunnelEnabled ||
        next.lanPort != _config.lanPort;
    final relayChanged = next.relayUrl != _config.relayUrl;
    _config = next;
    await next.save(configFile);
    if (lanChanged) {
      await _applyLan();
      await _applyTunnel();
    }
    if (relayChanged) await _applyRelay();
    return info();
  }

  /// The listener runs for Wi-Fi phones, the tunnel, or both. With only the
  /// tunnel on it listens on this Mac alone.
  Future<void> _applyLan() async {
    await lan.stop();
    _lanError = null;
    if (!_config.lanEnabled && !_config.tunnelEnabled) return;
    try {
      await lan.start(_config.lanPort, loopbackOnly: !_config.lanEnabled);
    } on SocketException catch (e) {
      _lanError =
          'Could not listen on port ${_config.lanPort}: '
          '${e.osError?.message ?? e.message}';
      log.warn('remote', _lanError!);
    }
  }

  Future<void> _applyRelay() async {
    await _relay?.stop();
    _relay = null;
    final raw = _config.relayUrl;
    final base = raw == null ? null : RelayConnector.parseBase(raw);
    if (base == null) return;
    _relay = RelayConnector(
      relayBase: base,
      hostId: identity.hostId,
      hostKey: identity.key,
      onClient: attach,
      log: log,
    )..start();
  }

  Future<void> _applyTunnel() async {
    await _tunnel?.stop();
    _tunnel = null;
    if (!_config.tunnelEnabled || !lan.isListening) {
      _beacon?.stop();
      return;
    }
    _tunnel = TunnelConnector(
      port: lan.port!,
      log: log,
      executable: tunnelExecutable,
      onAddress: _beacon?.addressChanged,
    )..start();
  }

  /// What the Connect phone screen needs to build its QR code.
  Future<Map<String, Object?>> info() async {
    final relay = _relay;
    final tunnel = _tunnel;
    final lanOn = _config.lanEnabled && lan.isListening;
    return {
      'publicKey': identity.publicKeyB64,
      'hostId': identity.hostId,
      'lanEnabled': _config.lanEnabled,
      'lanPort': lan.port ?? _config.lanPort,
      'lanListening': lanOn,
      'lanError': ?_lanError,
      'lanAddresses': lanOn ? await _lanAddresses() : <String>[],
      'tunnelEnabled': _config.tunnelEnabled,
      'tunnelStatus': tunnel?.status ?? 'off',
      'tunnelError':
          ?(tunnel?.lastError ?? (_config.tunnelEnabled ? _lanError : null)),
      'tunnelUrl': ?tunnel?.phoneUri?.toString(),
      'relayUrl': ?_config.relayUrl,
      'relayStatus': relay?.status ?? 'off',
      'relayError': ?relay?.lastError,
      'phoneRelayUrl': ?(relay == null
          ? null
          : RelayConnector.phoneUri(
              relay.relayBase,
              identity.hostId,
            ).toString()),
    };
  }
}
