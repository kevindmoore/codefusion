import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/connect_phone_dialog.dart';
import 'package:codefusion/features/settings/host_connection_dialog.dart';
import 'package:codefusion/features/settings/permission_rules_dialog.dart';
import 'package:codefusion/features/settings/router_settings_dialog.dart';
import 'package:codefusion/features/settings/setup_dialog.dart';
import 'package:flutter/foundation.dart';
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

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final project = widget.store.selectedProject.value;
        final currentEditor =
            project?.preferredExternalEditor ?? _selectedEditor;
        // A phone is the thing being paired, so it scans; only the Mac
        // shows the code.
        final mobile =
            defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS;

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
                child: Text(mobile ? 'Pair with Mac' : 'Change'),
              ),
            ),
            if (mobile)
              Text(
                'To connect: on your Mac open CodeFusion → Settings → '
                'Connect phone, then tap Pair with Mac here and scan the '
                'QR code.',
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              )
            else
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.qr_code_2, size: 18),
                title: const Text(
                  'Connect phone',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                subtitle: const Text(
                  'Show a QR code to scan with CodeFusion on your phone',
                  style: TextStyle(fontSize: 11),
                ),
                trailing: OutlinedButton(
                  onPressed: widget.store.isConnected.value
                      ? () => showConnectPhoneDialog(context, widget.store)
                      : null,
                  child: const Text('Show QR code'),
                ),
              ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.build_circle_outlined, size: 18),
              title: const Text(
                'Setup',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              subtitle: const Text(
                'AI coding tools, local model server, git and Flutter',
                style: TextStyle(fontSize: 11),
              ),
              trailing: OutlinedButton(
                onPressed: widget.store.isConnected.value
                    ? () => showSetupDialog(context, widget.store)
                    : null,
                child: const Text('Check'),
              ),
            ),
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.alt_route, size: 18),
              title: const Text(
                'Router model (Auto)',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              subtitle: const Text(
                'Your local model that picks Claude models in Auto mode',
                style: TextStyle(fontSize: 11),
              ),
              trailing: OutlinedButton(
                onPressed: widget.store.isConnected.value
                    ? () => showRouterSettingsDialog(context, widget.store)
                    : null,
                child: const Text('Configure'),
              ),
            ),
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.gpp_good_outlined, size: 18),
              title: const Text(
                'Tool permissions',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              subtitle: const Text(
                'Commands you chose to always allow or always deny',
                style: TextStyle(fontSize: 11),
              ),
              trailing: OutlinedButton(
                onPressed: widget.store.isConnected.value
                    ? () => showPermissionRulesDialog(context, widget.store)
                    : null,
                child: const Text('Manage'),
              ),
            ),
            const SizedBox(height: 8),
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
          ],
        );
      },
    );
  }
}
