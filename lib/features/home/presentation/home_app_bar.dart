import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/host_connection_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// Builds the responsive top [AppBar] for [HomeScreen].
PreferredSizeWidget buildHomeAppBar({
  required BuildContext context,
  required WorkspaceStore store,
  required bool isCompact,
  required VoidCallback onOpenCommandPalette,
  required VoidCallback onOpenShortcuts,
}) {
  return AppBar(
    title: Text.rich(
      TextSpan(
        text: 'Code',
        children: [
          TextSpan(
            text: 'Fusion',
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
        ],
      ),
    ),
    actions: [
      if (!isCompact) ...[
        IconButton(
          tooltip: 'Command Palette (Cmd+K)',
          icon: const Icon(Icons.terminal),
          onPressed: onOpenCommandPalette,
        ),
        IconButton(
          tooltip: 'Keyboard Shortcuts (⌘/)',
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
      if (isCompact)
        PopupMenuButton<String>(
          tooltip: 'Workspace Actions',
          onSelected: (value) {
            if (value == 'palette') {
              onOpenCommandPalette();
            } else if (value == 'shortcuts') {
              onOpenShortcuts();
            } else if (value == 'theme') {
              store.isDarkTheme.value = !store.isDarkTheme.value;
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'palette', child: Text('Command Palette')),
            PopupMenuItem(
              value: 'shortcuts',
              child: Text('Keyboard Shortcuts'),
            ),
            PopupMenuItem(
              value: 'theme',
              child: Text('Toggle Light / Dark Theme'),
            ),
          ],
        ),
    ],
  );
}
