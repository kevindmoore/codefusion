import 'package:codefusion/features/home/presentation/keyboard_shortcuts_dialog.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/projects/projects_panel.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The menu bar of the desktop app: CodeFusion, File, View and Window.
List<PlatformMenuItem> buildHomePlatformMenus({
  required BuildContext context,
  required WorkspaceStore store,
  required VoidCallback openSettings,
  required VoidCallback openCommandPalette,
  required void Function(String panelId) focusPanel,
  required VoidCallback reviewChanges,
  required VoidCallback resetLayout,
}) {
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
              shortcut: const SingleActivator(
                LogicalKeyboardKey.comma,
                meta: true,
              ),
              onSelected: openSettings,
            ),
          ],
        ),
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: 'Command Palette...',
              shortcut: const SingleActivator(
                LogicalKeyboardKey.keyK,
                meta: true,
              ),
              onSelected: openCommandPalette,
            ),
            PlatformMenuItem(
              label: 'Keyboard Shortcuts...',
              shortcut: const SingleActivator(
                LogicalKeyboardKey.slash,
                meta: true,
              ),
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
          shortcut: const SingleActivator(LogicalKeyboardKey.keyO, meta: true),
          onSelected: () => showAddProjectDialog(context, store),
        ),
        PlatformMenuItem(
          label: 'New Conversation',
          shortcut: const SingleActivator(LogicalKeyboardKey.keyN, meta: true),
          onSelected: () {
            final pid = store.selectedProjectId.value;
            if (pid != null) {
              store.createConversation(
                projectId: pid,
                title: 'New Conversation',
              );
            }
          },
        ),
        PlatformMenuItem(
          label: 'Review Changes',
          shortcut: const SingleActivator(LogicalKeyboardKey.keyR, meta: true),
          onSelected: reviewChanges,
        ),
      ],
    ),
    PlatformMenu(
      label: 'View',
      menus: [
        PlatformMenuItem(
          label: 'Toggle Light / Dark Theme',
          onSelected: () => store.isDarkTheme.value = !store.isDarkTheme.value,
        ),
        PlatformMenuItemGroup(
          members: [
            PlatformMenuItem(
              label: 'Projects',
              shortcut: const SingleActivator(
                LogicalKeyboardKey.digit1,
                meta: true,
              ),
              onSelected: () => focusPanel('projects'),
            ),
            PlatformMenuItem(
              label: 'AI Conversation',
              shortcut: const SingleActivator(
                LogicalKeyboardKey.digit2,
                meta: true,
              ),
              onSelected: () => focusPanel('conversation'),
            ),
            PlatformMenuItem(
              label: 'Changed Files',
              shortcut: const SingleActivator(
                LogicalKeyboardKey.digit3,
                meta: true,
              ),
              onSelected: () => focusPanel('changes'),
            ),
            PlatformMenuItem(
              label: 'Diff Viewer',
              shortcut: const SingleActivator(
                LogicalKeyboardKey.digit4,
                meta: true,
              ),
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
              label: 'Git & Worktrees',
              onSelected: () => focusPanel('history'),
            ),
            PlatformMenuItem(
              label: 'Diagnostics',
              onSelected: () => focusPanel('diagnostics'),
            ),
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
    ),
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
