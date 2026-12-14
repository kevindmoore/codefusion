import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/projects/projects_panel.dart';
import 'package:codefusion/features/workspace/docking_workspace.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(() async {
    await getIt.reset();
    configureDependencies();
  });

  testWidgets(
    'Phase 2 workspace: docking, project/conversation management, permissions, and Review Changes',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = getIt<WorkspaceStore>();
      final now = DateTime.now().toUtc();
      store.projects.value = [
        Project(
          id: 'p1',
          name: 'SampleProject',
          rootPath: '/tmp/sample_project',
          createdAt: now,
          updatedAt: now,
        ),
      ];
      store.conversationsByProject.value = {
        'p1': [
          Conversation(
            id: 'c1',
            projectId: 'p1',
            title: 'Build Phase 2',
            createdAt: now,
            updatedAt: now,
          ),
          Conversation(
            id: 'c2',
            projectId: 'p1',
            title: 'Archived Task',
            isArchived: true,
            createdAt: now,
            updatedAt: now,
          ),
        ],
      };
      store.selectedProjectId.value = 'p1';
      store.selectedConversationId.value = 'c1';
      store.pendingPermissions.value = const [
        PendingPermission(
          requestId: 'perm-1',
          conversationId: 'c1',
          toolName: 'Bash',
          description: 'Run flutter test',
        ),
      ];

      await tester.pumpWidget(const App());
      await tester.pumpAndSettle();

      // Docking panels visible (the side bar names them too, so look only
      // in the docks), with the Terminal in its own area.
      for (final tab in [
        'Projects',
        'AI Conversation',
        'Changed Files',
        'Terminal',
        'Runner Logs',
      ]) {
        expect(
          find.descendant(
            of: find.byType(DockingWorkspace),
            matching: find.text(tab),
          ),
          findsOneWidget,
          reason: '$tab tab',
        );
      }

      // Archived conversation is hidden by default; visible when toggled
      expect(find.text('Build Phase 2'), findsNWidgets(2));
      expect(find.text('Archived Task'), findsNothing);
      expect(find.byTooltip('Show Hidden'), findsNothing);
      await tester.tap(find.byTooltip('Show Archived'));
      await tester.pumpAndSettle();
      expect(find.text('Archived Task'), findsOneWidget);

      // Permission prompt can be approved
      expect(find.textContaining('Run flutter test'), findsOneWidget);
      await tester.tap(find.text('Allow once'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Run flutter test'), findsNothing);

      // Send a message
      await tester.enterText(
        find.widgetWithText(TextField, 'Assign development work...'),
        'Refactor dock',
      );
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      // No Host in this test: the message waits for the connection
      // instead of looking sent.
      expect(find.text('Queued: Refactor dock'), findsOneWidget);
      expect(find.textContaining('Not connected to the Host'), findsOneWidget);
      tester
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
          .removeCurrentSnackBar();
      await tester.pumpAndSettle();

      // Review Changes switches active tab to Diff Viewer
      store.changedFiles.value = const [
        GitChangedFile(
          path: 'lib/host/runner.dart',
          status: 'M',
          additions: 1,
          deletions: 1,
        ),
      ];
      store.hunksByFile.value = const {
        'lib/host/runner.dart': [
          DiffHunk(
            header: '@@ -10,2 +10,2 @@',
            oldStart: 10,
            oldCount: 2,
            newStart: 10,
            newCount: 2,
            lines: [
              DiffLine(
                kind: DiffLineKind.delete,
                content: 'final shell = true;',
                oldLineNumber: 10,
              ),
              DiffLine(
                kind: DiffLineKind.add,
                content: 'final shell = false;',
                newLineNumber: 10,
              ),
            ],
          ),
        ],
      };

      // Clean provider display name and concrete model selector are shown
      expect(find.text('Claude'), findsWidgets);
      expect(find.text('Claude Sonnet 5.5'), findsOneWidget);

      await tester.tap(find.text('Review Changes'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Select a Git project or click Review Changes to inspect diffs.',
        ),
        findsOneWidget,
      );

      // Clicking file in ChangedFilesPanel immediately shows diff (no modal)
      await tester.tap(find.text('runner.dart'));
      await tester.pumpAndSettle();
      expect(find.text('final shell = false;'), findsOneWidget);

      // Toggle Side-by-Side mode and Mark Reviewed
      await tester.tap(find.text('Side-by-Side'));
      await tester.pumpAndSettle();
      expect(find.textContaining('10  final shell = false;'), findsOneWidget);

      await tester.tap(find.text('Mark Reviewed'));
      await tester.pumpAndSettle();
      expect(find.text('Reviewed'), findsOneWidget);

      // Line-specific review comment + Send (1) button
      store.addReviewComment(
        filePath: 'lib/host/runner.dart',
        lineNumber: 10,
        text: 'Prefer const',
      );
      await tester.pumpAndSettle();
      expect(find.text('Comment (L10): Prefer const'), findsWidgets);
      expect(find.text('Send (1)'), findsOneWidget);

      // Phase 5: App Runner + Flutter Hot Reload + Runner Logs
      store.runnersByProject.value = const {
        'p1': [
          RunnerConfig(
            id: 'r-flutter',
            projectId: 'p1',
            name: 'Flutter macOS',
            executable: 'flutter',
            arguments: ['run', '--machine', '-d', 'macos'],
            moduleId: 'flutter',
          ),
        ],
      };
      store.runnerStatuses.value = const {'r-flutter': ProcessStatus.running};
      store.runnerLogs.value = [
        ProcessLogEvent(
          processId: 'r-flutter',
          isError: false,
          line: 'Flutter run key commands.',
          timestamp: now,
        ),
      ];
      await tester.pumpAndSettle();

      // The Terminal is the bottom area's first tab; switch to App Runner.
      expect(find.text('App Runner'), findsOneWidget);
      await tester.tap(find.text('App Runner'));
      await tester.pumpAndSettle();
      expect(find.text('Flutter macOS'), findsOneWidget);
      expect(find.byTooltip('Hot Reload'), findsOneWidget);
      expect(find.byTooltip('Hot Restart'), findsOneWidget);

      await tester.tap(find.text('Runner Logs'));
      await tester.pumpAndSettle();
      // Shown under its runner's name in the picker, without an id prefix.
      expect(find.text('Flutter run key commands.'), findsOneWidget);

      // Phase 6: Memory & Context + Optional LifeOS panel
      store.memoryEntries.value = [
        MemoryEntry(
          id: 'm1',
          projectId: 'p1',
          scope: MemoryScope.projectInstruction,
          title: 'No implicit shell',
          content: 'Always use runInShell: false',
          source: 'codefusion',
          updatedAt: now,
        ),
      ];
      store.intelligenceStatus.value = const IntelligenceStatus(
        frameworkId: 'lifeos',
        isInstalled: true,
        isEnabled: true,
        version: '8.761.0',
        mode: IntelligenceMode.wrapped,
      );
      // The dock's tab strip scrolls when its tabs don't fit. Its tabs are
      // draggable (to move panels), so scroll it directly, not by dragging.
      final tabStrip = tester.state<ScrollableState>(
        find
            .ancestor(
              of: find.text('Runner Logs').first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      tabStrip.position.jumpTo(tabStrip.position.maxScrollExtent);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Memory'));
      await tester.pumpAndSettle();
      expect(find.text('LifeOS v8.761.0 detected'), findsOneWidget);
      expect(find.text('No implicit shell'), findsOneWidget);

      // macOS: the menu bar. Elsewhere (tests run as Android): no menu
      // bar, but the menus' shortcuts are bound, with Ctrl.
      if (defaultTargetPlatform == TargetPlatform.macOS) {
        expect(find.byType(PlatformMenuBar), findsOneWidget);
      } else {
        expect(find.byType(PlatformMenuBar), findsNothing);
        bool isCtrlK(ShortcutActivator a) =>
            a is SingleActivator &&
            a.trigger == LogicalKeyboardKey.keyK &&
            a.control &&
            !a.meta;
        expect(
          find.byWidgetPredicate(
            (w) => w is CallbackShortcuts && w.bindings.keys.any(isCtrlK),
          ),
          findsOneWidget,
        );
      }

      // Add Project dialog Browse button populates path
      await tester.tap(find.byTooltip('Add Project'));
      await tester.pumpAndSettle();
      expect(find.text('Browse...'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Add Project dialog Browse button populates directory path', (
    tester,
  ) async {
    final store = getIt<WorkspaceStore>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProjectsPanel(
            store: store,
            pickDirectory: () async => '/Users/kevin/Projects/DemoApp',
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Add Project'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Browse...'));
    await tester.pumpAndSettle();

    expect(find.text('/Users/kevin/Projects/DemoApp'), findsOneWidget);
    expect(find.text('DemoApp'), findsOneWidget);
  });
}
