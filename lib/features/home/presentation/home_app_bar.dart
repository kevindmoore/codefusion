import 'package:codefusion/app/app_shortcuts.dart';
import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/presentation/brand_title.dart';
import 'package:codefusion/features/home/presentation/compact_app_bar_title.dart';
import 'package:codefusion/features/home/presentation/host_offline_chip.dart';
import 'package:codefusion/features/home/presentation/update_available_button.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/host_connection_dialog.dart';
import 'package:codefusion/services/host_launcher.dart';
import 'package:codefusion/services/update_checker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// Builds the responsive top [AppBar] for [HomeScreen].
PreferredSizeWidget buildHomeAppBar({
  required BuildContext context,
  required WorkspaceStore store,
  required bool isCompact,
  required VoidCallback onOpenCommandPalette,
  required VoidCallback onOpenShortcuts,
  VoidCallback? onOpenSettings,
  Signal<String>? compactPanelId,
}) {
  return AppBar(
    // Home is the root page. Without this, a panel's back step (the phone
    // file viewer) made the bar show a second back arrow next to the
    // panel's own.
    automaticallyImplyLeading: false,
    // On a phone the Chat tab names the open chat here.
    title: isCompact && compactPanelId != null
        ? CompactAppBarTitle(store: store, activePanelId: compactPanelId)
        : const BrandTitle(),
    actions: [
      if (!isCompact && getIt.isRegistered<UpdateChecker>())
        UpdateAvailableButton(checker: getIt<UpdateChecker>()),
      if (!isCompact) ...[
        // A search glass, not a terminal icon: this finds commands.
        IconButton(
          tooltip: 'Command Palette (${AppShortcuts.hint('K')})',
          icon: const Icon(Icons.search),
          onPressed: onOpenCommandPalette,
        ),
        IconButton(
          tooltip: 'Keyboard Shortcuts (${AppShortcuts.hint('/')})',
          icon: const Icon(Icons.keyboard_outlined),
          onPressed: onOpenShortcuts,
        ),
        SignalBuilder(
          builder: (context) {
            final dark = store.isDarkTheme.value;
            return IconButton(
              tooltip: dark ? 'Switch to Light Theme' : 'Switch to Dark Theme',
              icon: Icon(dark ? Icons.light_mode : Icons.dark_mode),
              onPressed: () => store.isDarkTheme.value = !dark,
            );
          },
        ),
      ],
      SignalBuilder(
        builder: (context) {
          final launcher = getIt.isRegistered<HostLauncher>()
              ? getIt<HostLauncher>()
              : null;
          if (launcher != null && HostOfflineChip.show(store, launcher)) {
            return HostOfflineChip(
              store: store,
              launcher: launcher,
              compact: isCompact,
            );
          }
          final connected = store.isConnected.value;
          final error = store.connectionError.value;
          final statusColor = connected
              ? context.cfColors.added
              : context.cfColors.warning;
          if (isCompact) {
            return IconButton(
              tooltip: connected
                  ? 'Host Connected'
                  : (error ?? 'Host Offline (tap to connect)'),
              icon: Icon(
                connected ? Icons.cloud_done : Icons.cloud_off,
                size: 20,
                color: statusColor,
              ),
              onPressed: connected
                  ? null
                  : () => showHostConnectionDialog(context, store),
            );
          }
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Tooltip(
              message: connected
                  ? 'Connected to CodeFusion Host'
                  : (error ?? 'Click to connect to CodeFusion Host'),
              child: ActionChip(
                avatar: Icon(
                  connected ? Icons.cloud_done : Icons.cloud_off,
                  size: 16,
                  color: statusColor,
                ),
                label: Text(connected ? 'Host Connected' : 'Host Offline'),
                onPressed: connected
                    ? null
                    : () => showHostConnectionDialog(context, store),
              ),
            ),
          );
        },
      ),
      if (!isCompact && onOpenSettings != null)
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: IconButton(
            tooltip: 'Settings (${AppShortcuts.hint(',')})',
            icon: const Icon(Icons.settings_outlined),
            onPressed: onOpenSettings,
          ),
        ),
      if (isCompact)
        PopupMenuButton<String>(
          tooltip: 'Workspace Actions',
          onSelected: (value) {
            if (value == 'settings') {
              onOpenSettings?.call();
            } else if (value == 'theme') {
              store.isDarkTheme.value = !store.isDarkTheme.value;
            }
          },
          itemBuilder: (_) => [
            if (onOpenSettings != null)
              const PopupMenuItem(value: 'settings', child: Text('Settings')),
            const PopupMenuItem(
              value: 'theme',
              child: Text('Toggle Light / Dark Theme'),
            ),
          ],
        ),
    ],
  );
}
