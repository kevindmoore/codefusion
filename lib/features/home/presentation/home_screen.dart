import 'dart:convert';

import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/presentation/home_app_bar.dart';
import 'package:codefusion/features/home/presentation/keyboard_shortcuts_dialog.dart';
import 'package:codefusion/features/home/presentation/mobile_workspace.dart';
import 'package:codefusion/features/home/presentation/workspace_panel_registry.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/projects/projects_panel.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:flutter/services.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _compactBreakpoint = 760.0;
  final _maximizedPanelId = signal<String?>(null);
  final _mobilePanelId = signal<String>('conversation');
  late final Signal<DockNode> _layoutSignal;

  DockNode _defaultLayout() => const DockSplit(
    axis: Axis.horizontal,
    weights: [0.24, 0.50, 0.26],
    children: [
      DockTabs(panelIds: ['projects']),
      DockSplit(
        axis: Axis.vertical,
        weights: [0.70, 0.30],
        children: [
          DockTabs(panelIds: ['conversation', 'diff', 'files']),
          DockTabs(
            panelIds: ['runners', 'logs', 'memory', 'diagnostics', 'settings'],
          ),
        ],
      ),
      DockTabs(panelIds: ['changes', 'history']),
    ],
  );

  @override
  void initState() {
    super.initState();
    _layoutSignal = signal<DockNode>(_defaultLayout());
    Future.microtask(() async {
      await getIt<WorkspaceStore>().connect();
      await _restoreLayout();
    });
  }

  Future<void> _restoreLayout() async {
    final client = getIt<HostClient>();
    if (!client.isConnected) return;
    try {
      final raw = await client.loadLayoutJson('default');
      if (raw != null && raw.isNotEmpty) {
        final jsonMap = (jsonDecode(raw) as Map).cast<String, Object?>();
        _layoutSignal.value = DockNode.fromJson(jsonMap);
      }
    } catch (_) {}
  }

  void _focusPanel(String panelId) {
    DockNode activate(DockNode node) {
      switch (node) {
        case DockTabs(:final panelIds):
          final idx = panelIds.indexOf(panelId);
          return idx >= 0
              ? DockTabs(panelIds: panelIds, activeIndex: idx)
              : node;
        case DockSplit(:final axis, :final weights, :final children):
          return DockSplit(
            axis: axis,
            weights: weights,
            children: children.map(activate).toList(),
          );
      }
    }

    _maximizedPanelId.value = null;
    _mobilePanelId.value = panelId;
    var current = _layoutSignal.value;
    if (!_containsPanel(current, panelId)) {
      current = _appendPanelToRightmostTabs(current, panelId);
    }
    _layoutSignal.value = activate(current);
  }

  void _resetLayout() {
    _maximizedPanelId.value = null;
    final next = _defaultLayout();
    _layoutSignal.value = next;
    _persistLayout(next);
  }

  bool _containsPanel(DockNode node, String panelId) {
    switch (node) {
      case DockTabs(:final panelIds):
        return panelIds.contains(panelId);
      case DockSplit(:final children):
        return children.any((c) => _containsPanel(c, panelId));
    }
  }

  DockNode _appendPanelToRightmostTabs(DockNode node, String panelId) {
    switch (node) {
      case DockTabs(:final panelIds):
        return DockTabs(
          panelIds: [...panelIds, panelId],
          activeIndex: panelIds.length,
        );
      case DockSplit(:final axis, :final weights, :final children):
        if (children.isEmpty) return node;
        final updated = [...children];
        updated[updated.length - 1] = _appendPanelToRightmostTabs(
          updated.last,
          panelId,
        );
        return DockSplit(axis: axis, weights: weights, children: updated);
    }
  }

  void _reviewChanges() {
    final store = getIt<WorkspaceStore>();
    store.turnFileFilter.value = null;
    store.refreshChangedFiles();
    _focusPanel('changes');
    _focusPanel('diff');
  }

  Future<void> _persistLayout(DockNode node) async {
    final client = getIt<HostClient>();
    if (!client.isConnected) return;
    await client.saveLayoutJson(
      id: 'default',
      name: 'Default Workspace',
      layoutJson: jsonEncode(node.toJson()),
      projectId: getIt<WorkspaceStore>().selectedProjectId.value,
    );
  }

  Future<void> _openCommandPalette(BuildContext context) async {
    final store = getIt<WorkspaceStore>();
    final commands = <(String, VoidCallback)>[
      ('Focus Projects Panel', () => _focusPanel('projects')),
      ('Focus AI Conversation', () => _focusPanel('conversation')),
      ('Focus Changed Files', () => _focusPanel('changes')),
      ('Focus Graphical Diff Viewer', () => _focusPanel('diff')),
      ('Focus Runner Logs', () => _focusPanel('logs')),
      ('Keyboard Shortcuts', () => showKeyboardShortcutsDialog(context)),
      (
        'Toggle Light / Dark Theme',
        () => store.isDarkTheme.value = !store.isDarkTheme.value,
      ),
    ];

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        var query = '';
        return StatefulBuilder(
          builder: (ctx, setState) {
            final filtered = commands
                .where((c) => c.$1.toLowerCase().contains(query.toLowerCase()))
                .toList();
            return AlertDialog(
              title: const Text('Command Palette'),
              // Up to 300 tall, but shrinks (the list scrolls) when the
              // keyboard leaves the dialog less room.
              content: SizedBox(
                width: 420,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 300),
                  child: Column(
                    children: [
                      TextField(
                        autofocus: true,
                        decoration: const InputDecoration(
                          hintText: 'Type a command...',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (v) => setState(() => query = v),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (_, i) {
                            final cmd = filtered[i];
                            return ListTile(
                              dense: true,
                              title: Text(cmd.$1),
                              onTap: () {
                                Navigator.of(ctx).pop();
                                cmd.$2();
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = getIt<WorkspaceStore>();
    final registry = buildWorkspacePanelRegistry(
      store: store,
      focusPanel: _focusPanel,
      onReviewChanges: _reviewChanges,
    );

    return PlatformMenuBar(
      menus: [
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
                  label: 'Command Palette...',
                  shortcut: const SingleActivator(
                    LogicalKeyboardKey.keyK,
                    meta: true,
                  ),
                  onSelected: () => _openCommandPalette(context),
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
            if (PlatformProvidedMenuItem.hasMenu(
              PlatformProvidedMenuItemType.quit,
            ))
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
              shortcut: const SingleActivator(
                LogicalKeyboardKey.keyO,
                meta: true,
              ),
              onSelected: () => showAddProjectDialog(context, store),
            ),
            PlatformMenuItem(
              label: 'New Conversation',
              shortcut: const SingleActivator(
                LogicalKeyboardKey.keyN,
                meta: true,
              ),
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
              shortcut: const SingleActivator(
                LogicalKeyboardKey.keyR,
                meta: true,
              ),
              onSelected: _reviewChanges,
            ),
          ],
        ),
        PlatformMenu(
          label: 'View',
          menus: [
            PlatformMenuItem(
              label: 'Toggle Light / Dark Theme',
              onSelected: () =>
                  store.isDarkTheme.value = !store.isDarkTheme.value,
            ),
            PlatformMenuItemGroup(
              members: [
                PlatformMenuItem(
                  label: 'Projects',
                  shortcut: const SingleActivator(
                    LogicalKeyboardKey.digit1,
                    meta: true,
                  ),
                  onSelected: () => _focusPanel('projects'),
                ),
                PlatformMenuItem(
                  label: 'AI Conversation',
                  shortcut: const SingleActivator(
                    LogicalKeyboardKey.digit2,
                    meta: true,
                  ),
                  onSelected: () => _focusPanel('conversation'),
                ),
                PlatformMenuItem(
                  label: 'Changed Files',
                  shortcut: const SingleActivator(
                    LogicalKeyboardKey.digit3,
                    meta: true,
                  ),
                  onSelected: () => _focusPanel('changes'),
                ),
                PlatformMenuItem(
                  label: 'Diff Viewer',
                  shortcut: const SingleActivator(
                    LogicalKeyboardKey.digit4,
                    meta: true,
                  ),
                  onSelected: () => _focusPanel('diff'),
                ),
                PlatformMenuItem(
                  label: 'Files',
                  onSelected: () => _focusPanel('files'),
                ),
                PlatformMenuItem(
                  label: 'App Runner',
                  onSelected: () => _focusPanel('runners'),
                ),
                PlatformMenuItem(
                  label: 'Runner Logs',
                  onSelected: () => _focusPanel('logs'),
                ),
                PlatformMenuItem(
                  label: 'Memory',
                  onSelected: () => _focusPanel('memory'),
                ),
                PlatformMenuItem(
                  label: 'Git & Worktrees',
                  onSelected: () => _focusPanel('history'),
                ),
                PlatformMenuItem(
                  label: 'Diagnostics',
                  onSelected: () => _focusPanel('diagnostics'),
                ),
                PlatformMenuItem(
                  label: 'Settings',
                  onSelected: () => _focusPanel('settings'),
                ),
              ],
            ),
            PlatformMenuItemGroup(
              members: [
                PlatformMenuItem(
                  label: 'Reset Workspace Layout',
                  onSelected: _resetLayout,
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
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < _compactBreakpoint;
          return Scaffold(
            appBar: buildHomeAppBar(
              context: context,
              store: store,
              isCompact: isCompact,
              onOpenCommandPalette: () => _openCommandPalette(context),
              onOpenShortcuts: () => showKeyboardShortcutsDialog(context),
            ),
            body: isCompact
                ? MobileWorkspace(
                    activePanelId: _mobilePanelId,
                    registry: registry,
                    conversationOpenRequests: store.conversationOpenRequests,
                  )
                : DockingWorkspace(
                    layoutSignal: _layoutSignal,
                    maximizedPanelId: _maximizedPanelId,
                    registry: registry,
                    onLayoutChanged: _persistLayout,
                  ),
          );
        },
      ),
    );
  }
}
