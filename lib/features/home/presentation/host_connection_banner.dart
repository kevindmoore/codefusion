import 'dart:async';

import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// A strip above the phone workspace while it is not connected to its Mac:
/// connecting, looking up a moved tunnel, or unreachable with a Retry
/// button. Hidden while connected and before pairing (the pairing screen
/// covers that).
class HostConnectionBanner extends StatelessWidget {
  const HostConnectionBanner({super.key, required this.store});

  final WorkspaceStore store;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        if (store.isConnected.value || store.needsPairing.value) {
          return const SizedBox.shrink();
        }
        final error = store.connectionError.value;
        final String label;
        final bool busy;
        if (store.isRediscovering.value) {
          label =
              "Your ${PlatformInfo.computer}'s tunnel moved. Looking up its new address…";
          busy = true;
        } else if (store.isConnecting.value) {
          label = 'Connecting to your ${PlatformInfo.computer}…';
          busy = true;
        } else if (error != null) {
          label =
              "Can't reach your ${PlatformInfo.computer}. Retrying automatically.";
          busy = false;
        } else {
          label = 'Connecting to your ${PlatformInfo.computer}…';
          busy = true;
        }
        final scheme = Theme.of(context).colorScheme;
        final warning = context.cfColors.warning;
        return Material(
          key: const ValueKey('host-connection-banner'),
          color: warning.withValues(alpha: 0.14),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            child: Row(
              children: [
                if (busy)
                  const SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(Icons.cloud_off, size: 16, color: warning),
                const SizedBox(width: 10),
                Expanded(
                  child: Tooltip(
                    message: error ?? label,
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: scheme.onSurface),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => unawaited(store.reconnectIfNeeded()),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
