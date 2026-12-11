import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/connect_scan_screen.dart';
import 'package:codefusion/features/settings/host_connection_dialog.dart';
import 'package:codefusion/services/connect_link.dart';
import 'package:codefusion/services/demo/demo_mode.dart';
import 'package:material_ui/material_ui.dart';

/// What a phone shows until it is paired with a Mac: how to pair, and a
/// Scan QR Code button. Before, a fresh install tried this phone's own
/// address, failed in silence, and showed an empty chat.
class PairingOnboarding extends StatefulWidget {
  const PairingOnboarding({super.key, required this.store});

  final WorkspaceStore store;

  @override
  State<PairingOnboarding> createState() => _PairingOnboardingState();
}

class _PairingOnboardingState extends State<PairingOnboarding> {
  bool _connecting = false;
  String? _error;

  Future<void> _scan() async {
    final link = await Navigator.of(context).push<ConnectLink>(
      MaterialPageRoute(builder: (_) => const ConnectScanScreen()),
    );
    if (link == null || !mounted) return;
    setState(() {
      _connecting = true;
      _error = null;
    });
    await widget.store.pairWith(
      uri: link.uri,
      token: link.token,
      hostKey: link.hostKey,
      alternates: link.alternates,
    );
    if (!mounted) return;
    setState(() {
      _connecting = false;
      _error = widget.store.isConnected.value
          ? null
          : (widget.store.connectionError.value ?? 'Could not connect.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 13, color: scheme.onSurfaceVariant);
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.phonelink, size: 48, color: scheme.primary),
                const SizedBox(height: 16),
                Text(
                  'Pair with your ${PlatformInfo.computer}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'CodeFusion on your phone controls the agents running on '
                  'your ${PlatformInfo.computer}. Pair once and it reconnects by itself.',
                  textAlign: TextAlign.center,
                  style: muted,
                ),
                const SizedBox(height: 20),
                _Step(
                  n: 1,
                  text: 'Open CodeFusion on your ${PlatformInfo.computer}.',
                ),
                _Step(n: 2, text: 'Go to Settings → Connect phone.'),
                _Step(n: 3, text: 'Tap Scan QR Code below and scan it.'),
                const SizedBox(height: 20),
                FilledButton.icon(
                  key: const ValueKey('pairing-scan'),
                  onPressed: _connecting ? null : _scan,
                  icon: _connecting
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.qr_code_scanner),
                  label: Text(_connecting ? 'Connecting…' : 'Scan QR Code'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: scheme.error),
                  ),
                ],
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _connecting
                      ? null
                      : () => showHostConnectionDialog(context, widget.store),
                  child: const Text('Enter address instead'),
                ),
                const Divider(height: 32),
                Text(
                  'No ${PlatformInfo.computer} handy? Look around a sample project first.',
                  textAlign: TextAlign.center,
                  style: muted,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const ValueKey('pairing-demo'),
                  onPressed: _connecting ? null : enterDemo,
                  icon: const Icon(Icons.science_outlined),
                  label: const Text('Try the demo'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.n, required this.text});

  final int n;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: scheme.primaryContainer,
            child: Text(
              '$n',
              style: TextStyle(fontSize: 12, color: scheme.onPrimaryContainer),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
