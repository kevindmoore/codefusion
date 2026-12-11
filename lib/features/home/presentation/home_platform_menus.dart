import 'dart:ui' show AppExitType;

import 'package:codefusion/app/app_shortcuts.dart';
import 'package:codefusion/features/home/presentation/keyboard_shortcuts_dialog.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/projects/projects_panel.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Starts a conversation in the selected project, if any.
void startNewConversation(WorkspaceStore store) {
  final pid = store.selectedProjectId.value;
  if (pid != null) {
    store.createConversation(projectId: pid, title: 'New Conversation');
  }
}

bool get _isWindows => defaultTargetPlatform == TargetPlatform.windows;

/// The menu bar of the desktop app. On macOS it is the system menu bar
/// (CodeFusion, File, View, Window); on Windows it is an in-window menu bar
/// (see `WindowMenuBar`) laid out the Windows way: File, View, Help.
/// Elsewhere only its shortcuts are bound (see [AppShortcuts.bindingsFor]).
/// Every item is also in the command palette.
List<PlatformMenuItem> buildHomePlatformMenus({
  required BuildContext context,
  required WorkspaceStore store,
  required VoidCallback openSettings,
  required VoidCallback openCommandPalette,
  required void Function(String panelId) focusPanel,
  required VoidCallback reviewChanges,
  required VoidCallback resetLayout,
}) {
  final viewMenu = _viewMenu(
    store: store,
    openSettings: openSettings,
    focusPanel: focusPanel,
    resetLayout: resetLayout,
  );
  if (_isWindows) {
    return _windowsMenus(
      context: context,
      store: store,
      openSettings: openSettings,
      openCommandPalette: openCommandPalette,
      reviewChanges: reviewChanges,
      viewMenu: viewMenu,
    );
  }
  return [
    PlatformMenu(
      label: 'CodeFusion',
      menus: [
        if (PlatformProvidedMenuItem.hasMenu(
          PlatformProvidedMenuItemType.about,
        ))
          const PlatformProvidedMenuItem(
            type: PlatformProvidedMenuItemType.about,
          ),
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: 'Settings...',
              shortcut: AppShortcuts.primary(LogicalKeyboardKey.comma),
              onSelected: openSettings,
            ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: 'Command Palette...',
              shortcut: AppShortcuts.primary(LogicalKeyboardKey.keyK),
              onSelected: openCommandPalette,
            ),
            PlatformMenuItem(
              label: 'Keyboard Shortcuts...',
              shortcut: AppShortcuts.primary(LogicalKeyboardKey.slash),
              onSelected: () => showKeyboardShortcutsDialog(context),
            ),
          ],
        ),
        if (PlatformProvidedMenuItem.hasMenu(PlatformProvidedMenuItemType.quit))
          const PlatformProvidedMenuItem(
            type: PlatformProvidedMenuItemType.quit,
          ),
      ],
    ),
    PlatformMenu(
      label: 'File',
      menus: [
        PlatformMenuItem(
          label: 'Add Project...',
          shortcut: AppShortcuts.primary(LogicalKeyboardKey.keyO),
          onSelected: () => showAddProjectDialog(context, store),
        ),
        PlatformMenuItem(
          label: 'New Conversation',
          shortcut: AppShortcuts.primary(LogicalKeyboardKey.keyN),
          onSelected: () => startNewConversation(store),
        ),
        PlatformMenuItem(
          label: 'Review Changes',
          shortcut: AppShortcuts.primary(LogicalKeyboardKey.keyR),
          onSelected: reviewChanges,
        ),
      ],
    ),
    viewMenu,
    PlatformMenu(
      label: 'Window',
      menus: [
        if (PlatformProvidedMenuItem.hasMenu(
          PlatformProvidedMenuItemType.minimizeWindow,
        ))
          const PlatformProvidedMenuItem(
            type: PlatformProvidedMenuItemType.minimizeWindow,
          ),
        if (PlatformProvidedMenuItem.hasMenu(
          PlatformProvidedMenuItemType.zoomWindow,
        ))
          const PlatformProvidedMenuItem(
            type: PlatformProvidedMenuItemType.zoomWindow,
          ),
      ],
    ),
  ];
}

/// The View menu, shared by macOS and Windows. On Windows `&` marks the
/// menu's Alt accelerator (Alt+V).
PlatformMenu _viewMenu({
  required WorkspaceStore store,
  required VoidCallback openSettings,
  required void Function(String panelId) focusPanel,
  required VoidCallback resetLayout,
}) {
  return PlatformMenu(
    label: _isWindows ? '&View' : 'View',
    menus: [
      PlatformMenuItem(
        label: 'Toggle Light / Dark Theme',
        onSelected: () => store.isDarkTheme.value = !store.isDarkTheme.value,
      ),
      PlatformMenuItemGroup(
        members: [
          PlatformMenuItem(
            label: 'Projects',
            shortcut: AppShortcuts.primary(LogicalKeyboardKey.digit1),
            onSelected: () => focusPanel('projects'),
          ),
          PlatformMenuItem(
            label: 'AI Conversation',
            shortcut: AppShortcuts.primary(LogicalKeyboardKey.digit2),
            onSelected: () => focusPanel('conversation'),
          ),
          PlatformMenuItem(
            label: 'Changed Files',
            shortcut: AppShortcuts.primary(LogicalKeyboardKey.digit3),
            onSelected: () => focusPanel('changes'),
          ),
          PlatformMenuItem(
            label: 'Diff Viewer',
            shortcut: AppShortcuts.primary(LogicalKeyboardKey.digit4),
            onSelected: () => focusPanel('diff'),
          ),
          PlatformMenuItem(
            label: 'Files',
            onSelected: () => focusPanel('files'),
          ),
          PlatformMenuItem(
            label: 'App Runner',
            onSelected: () => focusPanel('runners'),
          ),
          PlatformMenuItem(
            label: 'Runner Logs',
            onSelected: () => focusPanel('logs'),
          ),
          PlatformMenuItem(
            label: 'Terminal',
            shortcut: const SingleActivator(
              LogicalKeyboardKey.backquote,
              control: true,
            ),
            onSelected: () => focusPanel('terminal'),
          ),
          PlatformMenuItem(
            label: 'Memory',
            onSelected: () => focusPanel('memory'),
          ),
          PlatformMenuItem(
            // `&&` is a literal `&` in an accelerator label.
            label: _isWindows ? 'Git && Worktrees' : 'Git & Worktrees',
            onSelected: () => focusPanel('history'),
          ),
          PlatformMenuItem(
            label: 'Diagnostics',
            onSelected: () => focusPanel('diagnostics'),
          ),
          // Windows has Settings in the File menu instead.
          if (!_isWindows)
            PlatformMenuItem(label: 'Settings', onSelected: openSettings),
        ],
      ),
      PlatformMenuItemGroup(
        members: [
          PlatformMenuItem(
            label: 'Reset Workspace Layout',
            onSelected: resetLayout,
          ),
        ],
      ),
    ],
  );
}

/// The Windows layout: Settings and Exit in File, About in Help, and `&`
/// marking each menu's Alt accelerator. Minimize, maximize and close are on
/// the title bar, so there is no Window menu.
List<PlatformMenuItem> _windowsMenus({
  required BuildContext context,
  required WorkspaceStore store,
  required VoidCallback openSettings,
  required VoidCallback openCommandPalette,
  required VoidCallback reviewChanges,
  required PlatformMenu viewMenu,
}) {
  return [
    PlatformMenu(
      label: '&File',
      menus: [
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: '&Add Project...',
              shortcut: AppShortcuts.primary(LogicalKeyboardKey.keyO),
              onSelected: () => showAddProjectDialog(context, store),
            ),
            PlatformMenuItem(
              label: '&New Conversation',
              shortcut: AppShortcuts.primary(LogicalKeyboardKey.keyN),
              onSelected: () => startNewConversation(store),
            ),
            PlatformMenuItem(
              label: '&Review Changes',
              shortcut: AppShortcuts.primary(LogicalKeyboardKey.keyR),
              onSelected: reviewChanges,
            ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: '&Settings...',
              shortcut: AppShortcuts.primary(LogicalKeyboardKey.comma),
              onSelected: openSettings,
            ),
          ],
        ),
        PlatformMenuItem(
          label: 'E&xit',
          onSelected: () =>
              ServicesBinding.instance.exitApplication(AppExitType.cancelable),
        ),
      ],
    ),
    viewMenu,
    PlatformMenu(
      label: '&Help',
      menus: [
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: '&Command Palette...',
              shortcut: AppShortcuts.primary(LogicalKeyboardKey.keyK),
              onSelected: openCommandPalette,
            ),
            PlatformMenuItem(
              label: '&Keyboard Shortcuts...',
              shortcut: AppShortcuts.primary(LogicalKeyboardKey.slash),
              onSelected: () => showKeyboardShortcutsDialog(context),
            ),
          ],
        ),
        PlatformMenuItem(
          label: '&About CodeFusion',
          onSelected: () => showCodeFusionAboutDialog(context),
        ),
      ],
    ),
  ];
}

/// The About box where the platform has none of its own: name, icon,
/// version and the open-source licenses.
Future<void> showCodeFusionAboutDialog(BuildContext context) async {
  final info = await PackageInfo.fromPlatform();
  if (!context.mounted) return;
  showAboutDialog(
    context: context,
    applicationName: 'CodeFusion',
    applicationVersion: info.version,
    applicationIcon: Image.asset(
      'assets/icon/app_icon.png',
      width: 48,
      height: 48,
    ),
  );
}
