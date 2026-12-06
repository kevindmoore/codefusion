import 'dart:io';

import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/settings/connect_scan_screen.dart';
import 'package:codefusion/services/connect_link.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:material_ui/material_ui.dart';

/// Prompts the user to configure and connect to a CodeFusion Host URL
/// (e.g. a reverse-tunneled `wss://` domain or `ws://127.0.0.1:7420`).
Future<void> showHostConnectionDialog(
  BuildContext context,
  WorkspaceStore store,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _HostConnectionDialog(store: store),
  );
}

class _HostConnectionDialog extends StatefulWidget {
  const _HostConnectionDialog({required this.store});

  final WorkspaceStore store;

  @override
  State<_HostConnectionDialog> createState() => _HostConnectionDialogState();
}

class _HostConnectionDialogState extends State<_HostConnectionDialog> {
  late final TextEditingController _urlController = TextEditingController(
    text: widget.store.client.uri.toString(),
  );
  late final TextEditingController _tokenController = TextEditingController(
    text: widget.store.client.accessToken ?? '',
  );
  String? _error;
  bool _connecting = false;
  bool _showToken = false;

  /// From a scanned code: the Host key the connection is encrypted to, and
  /// the fallback addresses. Typing a different address clears them.
  late String? _hostKey = widget.store.client.hostKey;
  late List<Uri> _alternates = widget.store.client.alternateUris;

  @override
  void dispose() {
    _urlController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  /// Phones and tablets can scan the Host's QR code; the desktop shows it.
  bool get _canScan => Platform.isIOS || Platform.isAndroid;

  Future<void> _scan() async {
    final link = await Navigator.of(context).push<ConnectLink>(
      MaterialPageRoute(builder: (_) => const ConnectScanScreen()),
    );
    if (link == null || !mounted) return;
    _urlController.text = link.uri.toString();
    _tokenController.text = link.token ?? '';
    setState(() {
      _hostKey = link.hostKey;
      _alternates = link.alternates;
    });
    await _connect();
  }

  void _addressEdited(String _) {
    if (_hostKey == null) return;
    setState(() {
      _hostKey = null;
      _alternates = const [];
    });
  }

  Future<void> _connect() async {
    final parsed = HostEndpointService.parseWebSocketUri(
      _urlController.text,
      encrypted: _hostKey != null,
    );
    if (parsed == null) {
      setState(
        () => _error =
            'Enter a valid URL. Remote Hosts must use wss:// or https:// '
            '(e.g. wss://host.domain.com); ws:// is only for this machine. '
            'To connect over Wi-Fi or a relay, scan the QR code instead.',
      );
      return;
    }

    setState(() {
      _error = null;
      _connecting = true;
    });

    final token = _tokenController.text.trim();
    if (getIt.isRegistered<HostEndpointService>()) {
      final endpoints = getIt<HostEndpointService>();
      await endpoints.saveEndpoint(
        uri: parsed,
        hostKey: _hostKey,
        alternates: _alternates,
      );
      await endpoints.saveAccessToken(token);
    }
    final client = widget.store.client;
    client.accessToken = token.isEmpty ? null : token;
    client.hostKey = _hostKey;
    client.alternateUris = _alternates;
    // Always reconnect so a changed token is presented to the Host.
    await client.disconnect();
    await client.setUri(parsed);
    await widget.store.connect();

    if (!mounted) return;
    if (widget.store.isConnected.value) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _connecting = false;
        _error =
            widget.store.connectionError.value ??
            'Could not connect to $parsed';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Connect to CodeFusion Host'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_canScan) ...[
                FilledButton.icon(
                  onPressed: _connecting ? null : _scan,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan QR code'),
                ),
                const SizedBox(height: 10),
              ],
              Text(
                _canScan
                    ? 'Or enter your Host WebSocket or HTTPS reverse-tunnel '
                          'URL.'
                    : 'Enter your Host WebSocket or HTTPS reverse-tunnel URL.',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _urlController,
                autofocus: true,
                enabled: !_connecting,
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.none,
                decoration: InputDecoration(
                  labelText: 'Host URL',
                  hintText: 'https://codefusion.yourdomain.com',
                  border: const OutlineInputBorder(),
                  isDense: true,
                  errorText: _error,
                ),
                onChanged: _addressEdited,
                onSubmitted: (_) => _connect(),
              ),
              if (_hostKey != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.lock, size: 14, color: scheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _alternates.isEmpty
                            ? 'Encrypted end to end to the Mac you scanned.'
                            : 'Encrypted end to end to the Mac you scanned. '
                                  'Uses the relay when the Mac\'s Wi-Fi '
                                  'address can\'t be reached.',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _tokenController,
                enabled: !_connecting,
                obscureText: !_showToken,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: 'Access token',
                  helperText: 'From ~/.codefusion/host_token on the Host Mac',
                  border: const OutlineInputBorder(),
                  isDense: true,
                  suffixIcon: IconButton(
                    tooltip: _showToken ? 'Hide token' : 'Show token',
                    icon: Icon(
                      _showToken ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () => setState(() => _showToken = !_showToken),
                  ),
                ),
                onSubmitted: (_) => _connect(),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _connecting
                      ? null
                      : () {
                          _urlController.text = HostEndpointService.defaultUrl;
                          _addressEdited('');
                        },
                  child: const Text('Use Localhost (127.0.0.1:7420)'),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _connecting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _connecting ? null : _connect,
          child: Text(_connecting ? 'Connecting...' : 'Save & Connect'),
        ),
      ],
    );
  }
}
