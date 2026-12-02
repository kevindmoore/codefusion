import 'dart:convert';

import 'package:codefusion/app/di.dart';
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
  final _maximizedPanelId = signal<String?>(null);
  late final Signal<DockNode> _layoutSignal;

  @override
  void initState() {
    super.initState();
    _layoutSignal = signal<DockNode>(
      const DockSplit(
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
                panelIds: [
                  'runners',
                  'logs',
                  'memory',
                  'diagnostics',
                  'settings',
                ],
              ),
            ],
          ),
          DockTabs(panelIds: ['changes', 'history']),
        ],
      ),
    );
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
    _layoutSignal.value = activate(_layoutSignal.value);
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
              content: SizedBox(
                width: 420,
                height: 300,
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
              onSelected: () {
                store.refreshChangedFiles();
                _focusPanel('diff');
              },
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
                  onSelected: () => _focusPanel('projects'),
                ),
                PlatformMenuItem(
                  label: 'AI Conversation',
                  onSelected: () => _focusPanel('conversation'),
                ),
                PlatformMenuItem(
                  label: 'Diff Viewer',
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
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('CodeFusion'),
            actions: [
              IconButton(
                tooltip: 'Command Palette (Cmd+K)',
                icon: const Icon(Icons.terminal),
                onPressed: () => _openCommandPalette(context),
              ),
              SignalBuilder(
                builder: (context) {
                  final dark = store.isDarkTheme.value;
                  return IconButton(
                    tooltip: dark
                        ? 'Switch to Light Theme'
                        : 'Switch to Dark Theme',
                    icon: Icon(dark ? Icons.light_mode : Icons.dark_mode),
                    onPressed: () => store.isDarkTheme.value = !dark,
                  );
                },
              ),
              SignalBuilder(
                builder: (context) {
                  final connected = store.isConnected.value;
                  final error = store.connectionError.value;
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
                          color: connected ? Colors.green : Colors.orange,
                        ),
                        label: Text(
                          connected ? 'Host Connected' : 'Host Offline',
                        ),
                        onPressed: connected ? null : store.connect,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          body: DockingWorkspace(
            layoutSignal: _layoutSignal,
            maximizedPanelId: _maximizedPanelId,
            registry: registry,
            onLayoutChanged: _persistLayout,
          ),
        ),
      ),
    );
  }
}
