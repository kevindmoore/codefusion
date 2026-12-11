import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/connect_phone_dialog.dart';
import 'package:codefusion/features/settings/default_chat_setting.dart';
import 'package:codefusion/features/settings/external_editor_setting.dart';
import 'package:codefusion/features/settings/host_connection_dialog.dart';
import 'package:codefusion/features/settings/host_settings_section.dart';
import 'package:codefusion/features/settings/permission_rules_dialog.dart';
import 'package:codefusion/features/settings/router_settings_dialog.dart';
import 'package:codefusion/features/settings/setup_dialog.dart';
import 'package:codefusion/features/settings/update_setting.dart';
import 'package:codefusion/services/host_launcher.dart';
import 'package:codefusion/services/update_checker.dart';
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
  /// The bundled-Host launcher, when this Mac app has a Host to start.
  HostLauncher? get _launcher {
    if (!getIt.isRegistered<HostLauncher>()) return null;
    final launcher = getIt<HostLauncher>();
    return launcher.isAvailable ? launcher : null;
  }

  /// Forgets the Mac this phone is paired with, after asking.
  Future<void> _confirmUnpair() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Unpair from this ${PlatformInfo.computer}?'),
        content: Text(
          'This phone disconnects and forgets the ${PlatformInfo.computer}\'s address and access '
          'token. Nothing on the ${PlatformInfo.computer} is changed. To use it again, scan its '
          'QR code once more.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Unpair'),
          ),
        ],
      ),
    );
    if (ok == true) await widget.store.unpair();
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final project = widget.store.selectedProject.value;
        // A phone is the thing being paired, so it scans; only the Mac
        // shows the code.
        final mobile = PlatformInfo.isMobile;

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
                widget.store.hostUri.value.toString(),
                style: const TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                  fontFamilyFallback: monoFallback,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              trailing: OutlinedButton(
                onPressed: () =>
                    showHostConnectionDialog(context, widget.store),
                child: Text(
                  mobile ? 'Pair with your ${PlatformInfo.computer}' : 'Change',
                ),
              ),
            ),
            if (mobile && widget.store.isPaired)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const ValueKey('settings-unpair'),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: _confirmUnpair,
                  icon: const Icon(Icons.link_off, size: 16),
                  label: Text('Unpair from this ${PlatformInfo.computer}'),
                ),
              ),
            if (mobile)
              Text(
                'To connect: on your ${PlatformInfo.computer} open CodeFusion → Settings → '
                'Connect phone, then tap Pair with your ${PlatformInfo.computer} here and scan the '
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
            if (!mobile && _launcher != null) ...[
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 8),
              HostSettingsSection(store: widget.store, launcher: _launcher!),
              // The packaged Mac app: the one that has releases to update to.
              if (getIt.isRegistered<UpdateChecker>())
                UpdateSetting(checker: getIt<UpdateChecker>()),
            ],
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
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(
                Icons.notifications_active_outlined,
                size: 18,
              ),
              title: const Text(
                'Beep when the agent is done',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              subtitle: const Text(
                'Plays a sound once it has finished everything, not between '
                'queued messages',
                style: TextStyle(fontSize: 11),
              ),
              value: widget.store.beepWhenDone.value,
              onChanged: widget.store.setBeepWhenDone,
            ),
            const SizedBox(height: 8),
            const Divider(),
            const SizedBox(height: 8),
            const Text(
              'New Conversations',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(
              'Provider and model every new conversation starts with.',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            DefaultChatSetting(store: widget.store),
            if (!mobile) ...[
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 8),
              const Text(
                'External Editor',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 8),
              ExternalEditorSetting(
                project: project,
                canPickApplication: !kIsWeb,
                onChanged: (toolId) => widget.store.updateProject(
                  project!.copyWith(preferredExternalEditor: toolId),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
