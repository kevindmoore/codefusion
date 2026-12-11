import 'dart:async';
import 'dart:ui' show AppExitType;

import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/host_launch_state.dart';
import 'package:codefusion/services/host_launcher.dart';
import 'package:codefusion/services/host_service_channel.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// Settings → Host on the Mac: keep the bundled Host running after quit,
/// start it at login, and restart it. Shown only when the app has a
/// bundled Host ([HostLauncher.isAvailable]).
class HostSettingsSection extends StatefulWidget {
  const HostSettingsSection({
    super.key,
    required this.store,
    required this.launcher,
    this.quitApp,
  });

  final WorkspaceStore store;
  final HostLauncher launcher;

  /// Quits the app after "Quit and stop Host"; tests replace it.
  final Future<void> Function()? quitApp;

  @override
  State<HostSettingsSection> createState() => _HostSettingsSectionState();
}

class _HostSettingsSectionState extends State<HostSettingsSection> {
  String _loginStatus = HostServiceChannel.unsupported;
  bool _loginBusy = false;
  bool _restarting = false;
  bool _stopping = false;

  HostServiceChannel get _native => widget.launcher.native;

  @override
  void initState() {
    super.initState();
    unawaited(_loadLoginStatus());
  }

  Future<void> _loadLoginStatus() async {
    final status = await _native.loginItemStatus();
    if (mounted) setState(() => _loginStatus = status);
  }

  Future<void> _setLogin(bool enabled) async {
    setState(() => _loginBusy = true);
    String? error;
    try {
      _loginStatus = await _native.setLoginItem(enabled: enabled);
    } on PlatformException catch (e) {
      error = e.message ?? e.code;
    }
    if (!mounted) return;
    setState(() => _loginBusy = false);
    if (error != null) _snack("Couldn't change the login item: $error");
  }

  Future<void> _restart() async {
    setState(() => _restarting = true);
    final ok = await widget.launcher.restart();
    if (ok) await widget.store.reconnectIfNeeded();
    if (!mounted) return;
    setState(() => _restarting = false);
    _snack(
      ok
          ? 'CodeFusion Host restarted.'
          : (widget.launcher.lastError.value ?? "The Host didn't restart."),
    );
  }

  /// Stops the Host and then quits: without a Host the app can do nothing.
  Future<void> _quitAndStop() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quit and stop the Host?'),
        content: Text(
          'Running agent turns stop, and your phone can\'t reach this ${PlatformInfo.computer} '
          'until you open CodeFusion again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('confirm-quit-stop-host'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Quit and Stop'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _stopping = true);
    final stopped = await widget.launcher.stop();
    if (!mounted) return;
    if (!stopped) {
      setState(() => _stopping = false);
      _snack(widget.launcher.lastError.value ?? "The Host didn't stop.");
      return;
    }
    final quit =
        widget.quitApp ??
        () => ServicesBinding.instance.exitApplication(AppExitType.required);
    await quit();
  }

  void _snack(String text) =>
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    const title = TextStyle(fontWeight: FontWeight.w600, fontSize: 13);
    const small = TextStyle(fontSize: 11);
    final loginSupported =
        _loginStatus != HostServiceChannel.unsupported &&
        _loginStatus != HostServiceChannel.notFound;
    final loginOn =
        _loginStatus == HostServiceChannel.enabled ||
        _loginStatus == HostServiceChannel.requiresApproval;
    return SignalBuilder(
      builder: (context) {
        final state = widget.launcher.state.value;
        final busy =
            _restarting ||
            _stopping ||
            state == HostLaunchState.checking ||
            state == HostLaunchState.starting;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Host', style: title),
            const SizedBox(height: 4),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Keep CodeFusion Host running after you quit',
                style: TextStyle(fontSize: 13),
              ),
              subtitle: const Text(
                'Your phone and running agents keep working while the app '
                'is closed',
                style: small,
              ),
              value: widget.launcher.keepRunning.value,
              onChanged: (v) => unawaited(widget.launcher.setKeepRunning(v)),
            ),
            if (loginSupported)
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Start Host when you log in',
                  style: TextStyle(fontSize: 13),
                ),
                subtitle: Text(
                  _loginStatus == HostServiceChannel.requiresApproval
                      ? 'Allow CodeFusion in System Settings → General → '
                            'Login Items'
                      : 'Starts the Host without opening the app',
                  style: small,
                ),
                value: loginOn,
                onChanged: _loginBusy ? null : (v) => unawaited(_setLogin(v)),
              ),
            if (_loginStatus == HostServiceChannel.requiresApproval)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => unawaited(_native.openLoginItemsSettings()),
                  child: const Text('Open Login Items'),
                ),
              ),
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.restart_alt, size: 18),
              title: const Text('Restart Host', style: title),
              subtitle: const Text(
                'Stops the running Host (and any running turns) and starts '
                'the one bundled with CodeFusion',
                style: small,
              ),
              trailing: OutlinedButton(
                onPressed: busy ? null : () => unawaited(_restart()),
                child: Text(busy ? 'Working…' : 'Restart'),
              ),
            ),
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.power_settings_new, size: 18),
              title: const Text('Quit and stop Host', style: title),
              subtitle: const Text(
                'Stops the Host (and any running turns), then quits '
                'CodeFusion. Opening the app starts it again.',
                style: small,
              ),
              trailing: OutlinedButton(
                key: const ValueKey('quit-stop-host'),
                onPressed: busy ? null : () => unawaited(_quitAndStop()),
                child: Text(_stopping ? 'Stopping…' : 'Quit and Stop'),
              ),
            ),
          ],
        );
      },
    );
  }
}
