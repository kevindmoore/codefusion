import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/host_connection_dialog.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class SettingsPanel extends StatefulWidget {
  const SettingsPanel({super.key, required this.store});

  final WorkspaceStore store;

  @override
  State<SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends State<SettingsPanel> {
  String _selectedEditor = 'idea';
  String? _pairingUri;
  List<PairedDevice> _devices = const [];

  Future<void> _generateOffer() async {
    if (!widget.store.client.isConnected) return;
    final res = await widget.store.client.createPairingOffer();
    final devices = await widget.store.client.listPairedDevices();
    if (mounted) {
      setState(() {
        _pairingUri = res.offerUri;
        _devices = devices;
      });
    }
  }

  Future<void> _revokeDevice(String id) async {
    if (!widget.store.client.isConnected) return;
    await widget.store.client.revokePairedDevice(id);
    final devices = await widget.store.client.listPairedDevices();
    if (mounted) {
      setState(() => _devices = devices);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final project = widget.store.selectedProject.value;
        final currentEditor =
            project?.preferredExternalEditor ?? _selectedEditor;

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            const Text(
              'Host Connection',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 6),
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                widget.store.isConnected.value
                    ? Icons.cloud_done
                    : Icons.cloud_off,
                size: 18,
                color: widget.store.isConnected.value
                    ? context.cfColors.added
                    : context.cfColors.warning,
              ),
              title: Text(
                widget.store.client.uri.toString(),
                style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                overflow: TextOverflow.ellipsis,
              ),
              trailing: OutlinedButton(
                onPressed: () =>
                    showHostConnectionDialog(context, widget.store),
                child: const Text('Change'),
              ),
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            const Text(
              'External Editor',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: currentEditor,
              decoration: const InputDecoration(
                labelText: 'Preferred External Tool',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: const [
                DropdownMenuItem(value: 'idea', child: Text('IntelliJ IDEA')),
                DropdownMenuItem(value: 'vscode', child: Text('VS Code')),
                DropdownMenuItem(value: 'finder', child: Text('Finder')),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() => _selectedEditor = v);
                if (project != null) {
                  widget.store.projects.value = [
                    for (final p in widget.store.projects.value)
                      if (p.id == project.id)
                        p.copyWith(preferredExternalEditor: v)
                      else
                        p,
                  ];
                }
              },
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Mobile Remote Pairing',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                FilledButton.tonalIcon(
                  onPressed: _generateOffer,
                  icon: const Icon(Icons.qr_code, size: 16),
                  label: const Text('Create Pairing Offer'),
                ),
              ],
            ),
            if (_pairingUri != null) ...[
              const SizedBox(height: 8),
              SelectableText(
                _pairingUri!,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: _pairingUri!)),
                  icon: const Icon(Icons.copy, size: 14),
                  label: const Text('Copy Offer URI'),
                ),
              ),
            ],
            const SizedBox(height: 8),
            for (final d in _devices)
              ListTile(
                dense: true,
                leading: const Icon(Icons.phone_android, size: 18),
                title: Text(d.deviceName),
                subtitle: Text(
                  d.revokedAt == null ? 'Active' : 'Revoked',
                  style: TextStyle(
                    fontSize: 11,
                    color: d.revokedAt == null
                        ? context.cfColors.added
                        : context.cfColors.removed,
                  ),
                ),
                trailing: d.revokedAt == null
                    ? TextButton(
                        onPressed: () => _revokeDevice(d.id),
                        child: const Text('Revoke'),
                      )
                    : null,
              ),
          ],
        );
      },
    );
  }
}
