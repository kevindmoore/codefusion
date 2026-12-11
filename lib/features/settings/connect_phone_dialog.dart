import 'dart:async';

import 'package:codefusion/app/di.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/connect_link.dart';
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Shows the QR code the phone app scans to connect to this Host.
///
/// Normally the code points the phone at this Mac's Wi-Fi address and, for
/// when the phone is away, at the free Cloudflare tunnel and/or a relay. The
/// session is end-to-end encrypted to this Host's key, which the code also
/// carries. A self-run tunnel address can be used instead (Advanced).
Future<void> showConnectPhoneDialog(
  BuildContext context,
  WorkspaceStore store,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ConnectPhoneDialog(store: store),
  );
}

class _ConnectPhoneDialog extends StatefulWidget {
  const _ConnectPhoneDialog({required this.store});

  final WorkspaceStore store;

  @override
  State<_ConnectPhoneDialog> createState() => _ConnectPhoneDialogState();
}

class _ConnectPhoneDialogState extends State<_ConnectPhoneDialog> {
  final _custom = TextEditingController();
  final _relay = TextEditingController();
  RemoteAccessInfo? _info;
  String? _error;
  bool _busy = false;
  bool _useCustom = false;
  Timer? _poll;

  HostClient get _client => widget.store.client;

  HostEndpointService? get _endpoints =>
      getIt.isRegistered<HostEndpointService>()
      ? getIt<HostEndpointService>()
      : null;

  @override
  void initState() {
    super.initState();
    _endpoints?.loadPhoneAddress().then((saved) {
      if (mounted && _custom.text.isEmpty && saved.isNotEmpty) {
        setState(() {
          _custom.text = saved;
          _useCustom = true;
        });
      }
    });
    _refresh();
    // The relay status changes on its own (connecting, connected), so keep
    // it current while the dialog is open.
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _custom.dispose();
    _relay.dispose();
    super.dispose();
  }

  Future<void> _refresh() => _run(_client.remoteAccessInfo, quiet: true);

  Future<void> _run(
    Future<RemoteAccessInfo> Function() action, {
    bool quiet = false,
  }) async {
    if (!quiet) setState(() => _busy = true);
    try {
      final info = await action();
      if (!mounted) return;
      setState(() {
        _info = info;
        _error = null;
        if (_relay.text.isEmpty) _relay.text = info.relayUrl ?? '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = _info == null
            ? 'Could not read phone access settings from the Host. If the '
                  'Host is older than this app, restart it.'
            : '$e'.replaceFirst('Bad state: ', ''),
      );
    } finally {
      if (mounted && !quiet) setState(() => _busy = false);
    }
  }

  ConnectLink? get _link {
    final token = _client.accessToken;
    if (_useCustom) {
      final uri = HostEndpointService.parseWebSocketUri(_custom.text);
      // A phone cannot reach this Mac's own loopback address.
      if (uri == null || _isLoopback(uri)) return null;
      return ConnectLink(uri: uri, token: token);
    }
    final info = _info;
    if (info == null) return null;
    // Best first: the Wi-Fi address, then the free tunnel, then the relay.
    final tunnelText = info.tunnelUrl;
    final relayText = info.phoneRelayUrl;
    final routes = [
      ?info.lanUri,
      if (tunnelText != null) Uri.parse(tunnelText),
      if (relayText != null) Uri.parse(relayText),
    ];
    if (routes.isEmpty) return null;
    return ConnectLink(
      uri: routes.first,
      token: token,
      hostKey: info.publicKey,
      alternates: routes.skip(1).toList(),
    );
  }

  static bool _isLoopback(Uri uri) =>
      uri.host == 'localhost' ||
      uri.host == '::1' ||
      uri.host.startsWith('127.');

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    final link = _link;
    final token = _client.accessToken;
    return AlertDialog(
      title: const Text('Connect phone'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Scan this with the CodeFusion app on your phone '
                '(Connect to Host > Scan QR code).',
                style: small,
              ),
              const SizedBox(height: 12),
              _qr(link, scheme),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: small.copyWith(color: scheme.error)),
              ],
              const SizedBox(height: 8),
              if (!_useCustom) ..._directOptions(small, scheme),
              const SizedBox(height: 4),
              CheckboxListTile(
                key: const ValueKey('connect-phone-custom-toggle'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('Use my own tunnel address instead'),
                value: _useCustom,
                onChanged: (v) => setState(() => _useCustom = v ?? false),
              ),
              if (_useCustom)
                TextField(
                  key: const ValueKey('connect-phone-custom'),
                  controller: _custom,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: 'Address your phone connects to',
                    hintText: 'https://codefusion.yourdomain.com',
                    helperText:
                        'Your tunnel or VPS address (wss:// or https://)',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    errorText: _custom.text.trim().isNotEmpty && link == null
                        ? 'Use a wss:// or https:// address, not this ${PlatformInfo.computer}\'s '
                              'own 127.0.0.1'
                        : null,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              const SizedBox(height: 12),
              Text(
                token == null || token.isEmpty
                    ? 'This app has no Host access token saved, so the phone '
                          'will be asked for one. Save it first under Connect '
                          'to Host.'
                    : 'The code contains your Host access token, which gives '
                          'full control of this ${PlatformInfo.computer}. Do not share a '
                          'screenshot of it.',
                style: token == null || token.isEmpty
                    ? small.copyWith(color: scheme.error)
                    : small,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await _endpoints?.savePhoneAddress(_useCustom ? _custom.text : '');
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _qr(ConnectLink? link, ColorScheme scheme) {
    if (link == null) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Text(
            _useCustom
                ? 'Enter the address to show the QR code.'
                : 'Turn on Same Wi-Fi, the tunnel, or add a relay to show '
                      'the QR code.',
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ),
      );
    }
    final data = link.encode();
    return Center(
      child: Container(
        color: Colors.white,
        padding: const EdgeInsets.all(10),
        child: QrImageView(
          key: ValueKey(data),
          data: data,
          size: 220,
          errorCorrectionLevel: QrErrorCorrectLevel.M,
        ),
      ),
    );
  }

  /// How to install cloudflared on the Host's kind of computer. The Host
  /// is usually this computer; the desktop app is what shows this dialog.
  static String get _cloudflaredInstall => PlatformInfo.computer == 'PC'
      ? 'winget install --id Cloudflare.cloudflared'
      : 'brew install cloudflared';

  static String _tunnelText(RemoteAccessInfo? info) => switch (info) {
    null => 'Checking…',
    RemoteAccessInfo(tunnelEnabled: false) =>
      'Off. Lets your phone reach this ${PlatformInfo.computer} from any network. Needs '
          'cloudflared ($_cloudflaredInstall). The address changes when '
          'it restarts; a paired phone finds the new one by itself.',
    RemoteAccessInfo(tunnelStatus: 'connected', tunnelUrl: final String u) =>
      'Connected: ${Uri.parse(u).host}',
    RemoteAccessInfo(tunnelStatus: 'offline', tunnelError: final String e) => e,
    RemoteAccessInfo(tunnelStatus: 'offline') => 'Tunnel unreachable, retrying',
    _ => 'Starting…',
  };

  List<Widget> _directOptions(TextStyle small, ColorScheme scheme) {
    final info = _info;
    final lanText = switch (info) {
      null => 'Checking…',
      RemoteAccessInfo(lanError: final String e) => e,
      RemoteAccessInfo(lanListening: true, lanAddresses: [final a, ...]) =>
        'Phones on this network connect to $a:${info.lanPort}',
      RemoteAccessInfo(lanListening: true) =>
        'This ${PlatformInfo.computer} has no network address a phone can reach',
      _ => 'Off',
    };
    final relayText = switch (info?.relayStatus) {
      'connected' => 'Connected to the relay',
      'connecting' => 'Connecting to the relay…',
      'offline' => 'Relay unreachable: ${info?.relayError ?? 'retrying'}',
      _ => 'Off',
    };
    return [
      SwitchListTile(
        key: const ValueKey('connect-phone-lan'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Same Wi-Fi'),
        subtitle: Text(lanText, style: small),
        value: info?.lanEnabled ?? false,
        onChanged: info == null || _busy
            ? null
            : (on) => _run(() => _client.configureRemoteAccess(lanEnabled: on)),
      ),
      const SizedBox(height: 4),
      Text('Away from home', style: Theme.of(context).textTheme.titleSmall),
      SwitchListTile(
        key: const ValueKey('connect-phone-tunnel'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Free Cloudflare tunnel'),
        subtitle: Text(_tunnelText(info), style: small),
        value: info?.tunnelEnabled ?? false,
        onChanged: info == null || _busy
            ? null
            : (on) =>
                  _run(() => _client.configureRemoteAccess(tunnelEnabled: on)),
      ),
      const SizedBox(height: 6),
      Row(
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('connect-phone-relay'),
              controller: _relay,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Relay address',
                hintText: 'https://relay.example.com',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: info == null || _busy
                ? null
                : () => _run(
                    () => _client.configureRemoteAccess(
                      relayUrl: _relay.text.trim(),
                    ),
                  ),
            child: const Text('Save'),
          ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        '$relayText. The relay only passes along encrypted data; it cannot '
        'read your code or prompts.',
        style: small,
      ),
    ];
  }
}
