import 'dart:async';
import 'dart:io' show Platform;

import 'package:codefusion/app/app_shortcuts.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/app/window_menu_bar.dart';
import 'package:codefusion/features/home/presentation/command_palette_dialog.dart';
import 'package:codefusion/features/home/presentation/demo_banner.dart';
import 'package:codefusion/features/home/presentation/home_app_bar.dart';
import 'package:codefusion/features/home/presentation/home_platform_menus.dart';
import 'package:codefusion/features/home/presentation/host_connection_banner.dart';
import 'package:codefusion/features/home/presentation/keyboard_shortcuts_dialog.dart';
import 'package:codefusion/features/home/presentation/mobile_workspace.dart';
import 'package:codefusion/features/home/presentation/workspace_panel_registry.dart';
import 'package:codefusion/features/home/state/project_panels.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/projects/projects_panel.dart';
import 'package:codefusion/features/settings/pairing_onboarding.dart';
import 'package:codefusion/features/settings/settings_window.dart';
import 'package:codefusion/features/settings/setup_dialog.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:codefusion/features/workspace/minimized_panels_bar.dart';
import 'package:codefusion/features/workspace/panel_rail.dart';
import 'package:codefusion/services/host_launcher.dart';
import 'package:codefusion/services/notification_service.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  /// Phones and tablets always get the bottom-navigation layout, whatever
  /// their width: the docked desktop layout is built for a mouse and a big
  /// window, and on an unfolded foldable it is cramped. Replaceable in tests,
  /// which run on the desktop.
  @visibleForTesting
  static bool Function() isMobileDevice = _isMobileDevice;

  static bool _isMobileDevice() =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Panels a phone leaves out: they work on the Mac that runs the project.
  static const _macOnlyPanels = {'runners', 'logs', 'diagnostics'};

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _compactBreakpoint = 760.0;

  /// Below this width (an unfolded phone, a small tablet) three columns plus
  /// a bottom dock leave each panel too narrow, so a two-column layout is
  /// used instead.
  static const _tabletBreakpoint = 1100.0;
  final _mobilePanelId = signal<String>('conversation');
  final _panels = ProjectPanels(
    getIt<HostClient>(),
    getIt<WorkspaceStore>().selectedProjectId,
    saves: !HomeScreen.isMobileDevice(),
  );

  /// Git state can change outside CodeFusion (another git client, a
  /// terminal), and the folder watcher may not see it, so the change list is
  /// re-read whenever the window comes back to the front.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      // A phone's OS often closes the socket while the app is in the
      // background; reconnect at once rather than wait for the next retry.
      onResume: () async {
        if (getIt.isRegistered<NotificationService>()) {
          final notifications = getIt<NotificationService>()
            ..isForeground = true;
          // Back in the app: what they announced is on screen now.
          unawaited(notifications.clearAll());
        }
        final store = getIt<WorkspaceStore>();
        await store.reconnectIfNeeded();
        await store.refreshChangedFiles();
      },
      onInactive: _markBackgrounded,
      onPause: _markBackgrounded,
      onHide: _markBackgrounded,
    );
    Future.microtask(() async {
      // macOS: the bundled Host may still be starting (see HostLauncher).
      if (getIt.isRegistered<HostLauncher>()) {
        await getIt<HostLauncher>().startup;
      }
      await getIt<WorkspaceStore>().connect();
      await _panels.load();
      await _offerFirstRunSetup();
    });
  }

  void _markBackgrounded() {
    if (getIt.isRegistered<NotificationService>()) {
      getIt<NotificationService>().isForeground = false;
    }
  }

  /// Opens the setup screen the first time this Host is used.
  Future<void> _offerFirstRunSetup() async {
    final store = getIt<WorkspaceStore>();
    if (!store.client.isConnected) return;
    try {
      final status = await store.client.setupStatus();
      if (status.completedAt != null || !mounted) return;
      await showSetupDialog(
        context,
        store,
        firstRun: true,
        initialItems: status.items,
      );
    } catch (_) {
      // An older Host without setup: nothing to show.
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _panels.dispose();
    super.dispose();
  }

  /// The phone layout, where Settings stays a page of its own.
  bool _compact = false;

  void _openSettings() {
    if (_compact) {
      _mobilePanelId.value = 'settings';
      return;
    }
    showSettingsWindow(context, getIt<WorkspaceStore>());
  }

  void _focusPanel(String panelId) {
    // On the desktop Settings is a window, never a docked tab.
    if (panelId == 'settings') return _openSettings();
    _mobilePanelId.value = panelId;
    _panels.focus(panelId);
  }

  void _reviewChanges() {
    final store = getIt<WorkspaceStore>();
    store.turnFileFilter.value = null;
    store.refreshChangedFiles();
    _focusPanel('changes');
    _focusPanel('diff');
  }

  Future<void> _openCommandPalette(BuildContext context) async {
    final store = getIt<WorkspaceStore>();
    final onPhone = HomeScreen.isMobileDevice();
    // Every menu bar item is here too: Windows and Linux have no menu bar.
    final commands = <(String, VoidCallback)>[
      if (!onPhone) ...[
        ('Add Project...', () => showAddProjectDialog(context, store)),
        ('New Conversation', () => startNewConversation(store)),
        ('Review Changes', _reviewChanges),
        ('Reset Workspace Layout', _panels.reset),
      ],
      ('Focus Projects Panel', () => _focusPanel('projects')),
      ('Focus AI Conversation', () => _focusPanel('conversation')),
      ('Focus Changed Files', () => _focusPanel('changes')),
      ('Focus Graphical Diff Viewer', () => _focusPanel('diff')),
      if (!onPhone) ('Focus Runner Logs', () => _focusPanel('logs')),
      ('Open Terminal', () => _focusPanel('terminal')),
      ('Files', () => _focusPanel('files')),
      ('Git & Worktrees', () => _focusPanel('history')),
      if (!onPhone) ('App Runner', () => _focusPanel('runners')),
      ('Memory', () => _focusPanel('memory')),
      if (!onPhone) ('Diagnostics', () => _focusPanel('diagnostics')),
      ('Settings', _openSettings),
      ('Keyboard Shortcuts', () => showKeyboardShortcutsDialog(context)),
      if (defaultTargetPlatform == TargetPlatform.windows)
        ('About CodeFusion', () => showCodeFusionAboutDialog(context)),
      (
        'Toggle Light / Dark Theme',
        () => store.isDarkTheme.value = !store.isDarkTheme.value,
      ),
    ];
    await showCommandPaletteDialog(context, commands);
  }

  /// The single-panel layout. On a phone it is replaced by the pairing
  /// screen until paired, and shows a connection banner while offline.
  Widget _phoneBody(
    WorkspaceStore store,
    Map<String, WorkspacePanelDescriptor> registry,
  ) {
    final workspace = MobileWorkspace(
      activePanelId: _mobilePanelId,
      registry: registry,
      conversationOpenRequests: store.conversationOpenRequests,
    );
    if (!PlatformInfo.isMobile) return workspace;
    return SignalBuilder(
      builder: (context) => store.needsPairing.value
          ? PairingOnboarding(store: store)
          : Column(
              children: [
                if (isDemoMode) const DemoBanner(),
                HostConnectionBanner(store: store),
                Expanded(child: workspace),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = getIt<WorkspaceStore>();
    final registry = buildWorkspacePanelRegistry(
      store: store,
      focusPanel: _focusPanel,
      // A phone shows one panel at a time, so it moves on to the chat. The
      // docks go back to how the project was left instead.
      onOpenProject: () {
        if (_compact) _focusPanel('conversation');
      },
      onReviewChanges: _reviewChanges,
    );
    // Running the app and reading its logs and diagnostics happen on the
    // Mac that hosts the project, so a phone doesn't offer them.
    if (HomeScreen.isMobileDevice()) {
      registry.removeWhere((id, _) => HomeScreen._macOnlyPanels.contains(id));
    }

    final menus = buildHomePlatformMenus(
      context: context,
      store: store,
      openSettings: _openSettings,
      openCommandPalette: () => _openCommandPalette(context),
      focusPanel: _focusPanel,
      reviewChanges: _reviewChanges,
      resetLayout: _panels.reset,
    );
    // macOS shows the menus in its menu bar, which also handles their
    // shortcuts. Elsewhere the same shortcuts are bound here (a Material
    // menu bar only displays them), and every menu item is in the command
    // palette. The Focus catches the keys while nothing else has focus.
    Widget withMenus(Widget child) =>
        defaultTargetPlatform == TargetPlatform.macOS
        ? PlatformMenuBar(menus: menus, child: child)
        : CallbackShortcuts(
            bindings: AppShortcuts.bindingsFor(menus),
            child: Focus(autofocus: true, skipTraversal: true, child: child),
          );
    // Windows also gets an in-window menu bar above the app bar, except in
    // a narrow window, which uses the command palette like a phone.
    final windowsMenuBar = defaultTargetPlatform == TargetPlatform.windows;

    return withMenus(
      LayoutBuilder(
        builder: (context, constraints) {
          final isCompact =
              HomeScreen.isMobileDevice() ||
              constraints.maxWidth < _compactBreakpoint;
          _panels.isTablet =
              !isCompact && constraints.maxWidth < _tabletBreakpoint;
          _compact = isCompact;
          final scaffold = Scaffold(
            appBar: buildHomeAppBar(
              context: context,
              store: store,
              isCompact: isCompact,
              onOpenCommandPalette: () => _openCommandPalette(context),
              onOpenShortcuts: () => showKeyboardShortcutsDialog(context),
              onOpenSettings: _openSettings,
              compactPanelId: _mobilePanelId,
            ),
            body: isCompact
                ? _phoneBody(store, registry)
                : Column(
                    children: [
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PanelRail(
                              registry: registry,
                              layoutSignal: _panels.layout,
                              maximizedPanelId: _panels.maximized,
                              minimizedPanelIds: _panels.minimized,
                              onOpen: _focusPanel,
                              onOpenSettings: _openSettings,
                            ),
                            Expanded(
                              child: DockingWorkspace(
                                key: ValueKey(_panels.isTablet),
                                layoutSignal: _panels.layout,
                                maximizedPanelId: _panels.maximized,
                                minimizedPanelIds: _panels.minimized,
                                onMinimizePanel: _panels.minimize,
                                onRestoreAllMinimized:
                                    _panels.restoreAllMinimized,
                                registry: registry,
                              ),
                            ),
                          ],
                        ),
                      ),
                      MinimizedPanelsBar(
                        minimizedPanelIds: _panels.minimized,
                        registry: registry,
                        onRestore: _focusPanel,
                        onRestoreAll: _panels.restoreAllMinimized,
                      ),
                    ],
                  ),
          );
          if (!windowsMenuBar || isCompact) return scaffold;
          return Column(
            children: [
              WindowMenuBar(menus: menus),
              Expanded(child: scaffold),
            ],
          );
        },
      ),
    );
  }
}
