import 'dart:async';

import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/host_launch_state.dart';
import 'package:codefusion/services/host_launcher.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// App bar status on the Mac when the bundled Host is starting or isn't
/// running, with a Start button. [show] says when to use it instead of the
/// usual connection chip.
class HostOfflineChip extends StatelessWidget {
  const HostOfflineChip({
    super.key,
    required this.store,
    required this.launcher,
    required this.compact,
  });

  final WorkspaceStore store;
  final HostLauncher launcher;
  final bool compact;

  /// Whether the chip applies: the app is offline and the launcher knows
  /// the local Host is starting or not running. Reads signals, so call it
  /// inside a [SignalBuilder].
  static bool show(WorkspaceStore store, HostLauncher launcher) {
    if (!launcher.isAvailable || store.isConnected.value) return false;
    return switch (launcher.state.value) {
      HostLaunchState.checking ||
      HostLaunchState.starting ||
      HostLaunchState.stopped ||
      HostLaunchState.failed => true,
      _ => false,
    };
  }

  Future<void> _start() async {
    if (await launcher.ensureRunning()) await store.reconnectIfNeeded();
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final state = launcher.state.value;
        final busy =
            state == HostLaunchState.checking ||
            state == HostLaunchState.starting;
        final error = launcher.lastError.value;
        final label = busy
            ? 'Starting CodeFusion Host…'
            : "CodeFusion Host isn't running";
        final color = context.cfColors.warning;
        final spinner = SizedBox.square(
          dimension: compact ? 18 : 14,
          child: const CircularProgressIndicator(strokeWidth: 2),
        );
        if (compact) {
          return IconButton(
            tooltip: busy ? label : '$label. Tap to start it.',
            icon: busy
                ? spinner
                : Icon(Icons.power_settings_new, size: 20, color: color),
            onPressed: busy ? null : () => unawaited(_start()),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Tooltip(
            message: busy
                ? 'Starting the Host bundled with CodeFusion'
                : (error ?? 'Start the Host bundled with CodeFusion'),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy)
                  spinner
                else
                  Icon(Icons.cloud_off, size: 16, color: color),
                const SizedBox(width: 8),
                Text(label, style: const TextStyle(fontSize: 13)),
                if (!busy) ...[
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: () => unawaited(_start()),
                    child: const Text('Start'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
