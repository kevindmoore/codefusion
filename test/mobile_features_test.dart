import 'dart:io';

import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/files/file_explorer_panel.dart';
import 'package:codefusion/features/home/presentation/home_app_bar.dart';
import 'package:codefusion/features/home/presentation/mobile_workspace.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/projects/add_project_dialog.dart';
import 'package:codefusion/features/settings/host_connection_dialog.dart';
import 'package:codefusion/features/settings/settings_panel.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:codefusion/services/notification_service.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

void main() {
  testWidgets(
    'MobileWorkspace hides Terminal and pops panel history on system back',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final activePanel = signal<String>('conversation');
      final registry = {
        'projects': WorkspacePanelDescriptor(
          id: 'projects',
          title: 'Projects',
          icon: Icons.folder_outlined,
          builder: (_) => const Center(child: Text('Projects View')),
        ),
        'conversation': WorkspacePanelDescriptor(
          id: 'conversation',
          title: 'AI Conversation',
          icon: Icons.chat_outlined,
          builder: (_) => const Center(child: Text('Conversation View')),
        ),
        'changes': WorkspacePanelDescriptor(
          id: 'changes',
          title: 'Changed Files',
          icon: Icons.difference_outlined,
          builder: (_) => const Center(child: Text('Changes View')),
        ),
        'diff': WorkspacePanelDescriptor(
          id: 'diff',
          title: 'Diff Viewer',
          icon: Icons.compare_arrows,
          builder: (_) => const Center(child: Text('Diff View')),
        ),
        'terminal': WorkspacePanelDescriptor(
          id: 'terminal',
          title: 'Terminal',
          icon: Icons.terminal,
          builder: (_) => const Center(child: Text('Terminal View')),
        ),
        'settings': WorkspacePanelDescriptor(
          id: 'settings',
          title: 'Settings',
          icon: Icons.settings_outlined,
          builder: (_) => const Center(child: Text('Settings View')),
        ),
      };

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: MobileWorkspace(
              activePanelId: activePanel,
              registry: registry,
            ),
          ),
        ),
      );

      // More sheet must not offer Terminal on mobile.
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Terminal'), findsNothing);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Settings View'), findsOneWidget);

      // Switch to Projects, then back twice: Projects -> Settings -> Conversation.
      await tester.tap(find.text('Projects'));
      await tester.pump();
      expect(find.text('Projects View'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Settings View'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Conversation View'), findsOneWidget);
    },
  );

  testWidgets('Compact AppBar hides desktop menu items and exposes Settings', (
    tester,
  ) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:7420')));
    var openedSettings = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Builder(
          builder: (context) => Scaffold(
            appBar: buildHomeAppBar(
              context: context,
              store: store,
              isCompact: true,
              onOpenCommandPalette: () {},
              onOpenShortcuts: () {},
              onOpenSettings: () => openedSettings = true,
            ),
            body: const SizedBox.shrink(),
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Workspace Actions'));
    await tester.pumpAndSettle();

    expect(find.text('Command Palette'), findsNothing);
    expect(find.text('Keyboard Shortcuts'), findsNothing);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Toggle Light / Dark Theme'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(openedSettings, isTrue);
  });

  testWidgets(
    'FileExplorerPanel uses master/detail layout on phone widths and returns on back',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('cf_files_mobile_');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/hello.dart').writeAsStringSync('void main() {}\n');

      final store = WorkspaceStore(
        HostClient(Uri.parse('ws://127.0.0.1:7420')),
      );
      final now = DateTime.now().toUtc();
      store.projects.value = [
        Project(
          id: 'p1',
          name: 'Demo',
          rootPath: dir.path,
          createdAt: now,
          updatedAt: now,
        ),
      ];
      store.selectedProjectId.value = 'p1';

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(body: FileExplorerPanel(store: store)),
        ),
      );
      await tester.pumpAndSettle();

      // Master view: file list visible, viewer hidden.
      expect(find.text('hello.dart'), findsOneWidget);
      expect(find.byTooltip('Back to files'), findsNothing);

      // Tap file -> full-width detail view with Back button.
      await tester.tap(find.text('hello.dart'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Back to files'), findsOneWidget);
      expect(find.textContaining('hello.dart'), findsOneWidget);

      // System back pops the detail view back to the file tree.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byTooltip('Back to files'), findsNothing);
      expect(find.text('hello.dart'), findsOneWidget);

      // Leaving the panel with a file open (another tab) must not crash;
      // found on the iPhone simulator.
      await tester.tap(find.text('hello.dart'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(body: Text('Chat')),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Desktop-only controls are hidden on mobile platforms', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:7420')));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(body: SettingsPanel(store: store)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('External Editor'), findsNothing);

    // HostConnectionDialog hides Use Localhost on mobile.
    showHostConnectionDialog(tester.element(find.byType(SettingsPanel)), store);
    await tester.pumpAndSettle();
    expect(find.text('Use Localhost (127.0.0.1:7420)'), findsNothing);
    expect(find.text('Scan QR code'), findsOneWidget);

    // A typed remote address without a Host key says it is TLS only; the
    // phone's own machine (loopback) does not.
    final tlsOnly = find.byKey(const Key('host-connection-tls-only'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Host URL'),
      'wss://codefusion.example.com',
    );
    await tester.pump();
    expect(tlsOnly, findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Host URL'),
      'ws://127.0.0.1:7420',
    );
    await tester.pump();
    expect(tlsOnly, findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // AddProjectDialog hides Browse... on mobile.
    showAddProjectDialog(tester.element(find.byType(SettingsPanel)), store);
    await tester.pumpAndSettle();
    expect(find.text('Browse...'), findsNothing);
  });

  test('NotificationService notifies only when backgrounded', () async {
    final sent = <({String title, String body, String? payload})>[];
    final service = NotificationService(
      sender:
          ({
            required id,
            required title,
            required body,
            required channelId,
            required channelName,
            payload,
          }) async {
            sent.add((title: title, body: body, payload: payload));
          },
    );

    // Foreground: silent.
    service.isForeground = true;
    await service.notifyTurnCompleted(conversationId: 'c1', title: 'Fix tests');
    await service.notifyPermissionRequired(
      conversationId: 'c1',
      toolName: 'Bash',
      description: 'Run flutter test',
    );
    expect(sent, isEmpty);

    // Background: delivers both notifications.
    service.isForeground = false;
    await service.notifyTurnCompleted(conversationId: 'c1', title: 'Fix tests');
    await service.notifyPermissionRequired(
      conversationId: 'c1',
      toolName: 'Bash',
      description: 'Run flutter test',
    );
    expect(sent, hasLength(2));
    expect(sent[0].title, 'Agent finished');
    expect(sent[0].body, 'Fix tests');
    expect(sent[0].payload, 'c1');
    expect(sent[1].title, 'Permission needed: Bash');
    expect(sent[1].body, 'Run flutter test');
  });

  test('one notification per chat: replaced, and cleared on return', () async {
    final shown = <int, String>{};
    final service = NotificationService(
      sender: ({
        required id,
        required title,
        required body,
        required channelId,
        required channelName,
        payload,
      }) async => shown[id] = '$title / $body',
      canceller: (id) async => id == null ? shown.clear() : shown.remove(id),
    )..isForeground = false;

    Future<void> prompt(String cid, String what) =>
        service.notifyPermissionRequired(
          conversationId: cid,
          toolName: 'Bash',
          description: what,
        );

    await prompt('c1', 'ls');
    await prompt('c1', 'pwd');
    await prompt('c2', 'make');
    expect(shown.values, [
      'Permission needed: Bash / pwd',
      'Permission needed: Bash / make',
    ]);

    // Two turns of c1 finish: one "finished", and its prompt is gone.
    await service.notifyTurnCompleted(conversationId: 'c1', title: 'A');
    await service.notifyTurnCompleted(conversationId: 'c1', title: 'B');
    expect(shown.values, [
      'Permission needed: Bash / make',
      'Agent finished / B',
    ]);

    await service.clearAll();
    expect(shown, isEmpty);
  });
}
