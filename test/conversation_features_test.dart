import 'package:codefusion/features/conversation/conversation_panel.dart';
import 'package:codefusion/features/conversation/permission_summary.dart';
import 'package:codefusion/features/git/changed_files_panel.dart';
import 'package:codefusion/features/git/git_file_tree_list.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/projects/projects_panel.dart';
import 'package:codefusion/features/runners/declarative_module_form.dart';
import 'package:codefusion/features/runners/runner_panel.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('PermissionSummary infers clear titles and extracts JSON commands', () {
    final merge = PermissionSummary.fromPermission(
      'bash',
      'git merge fix/high-severity',
    );
    expect(merge.title, 'Merge Git branch');
    expect(merge.detail, 'git merge fix/high-severity');

    final jsonTool = PermissionSummary.fromPermission(
      'Tool',
      '{"title":"git status","rawInput":{"command":"git status && git worktree list"}}',
    );
    expect(jsonTool.title, 'Manage Git worktrees');
    expect(jsonTool.detail, 'git status && git worktree list');

    final inspectTool = PermissionSummary.fromPermission(
      'bash',
      'git status && git log --oneline -n 5',
    );
    expect(inspectTool.title, 'Inspect Git status & history');

    final editSummary = PermissionSummary.summarizeTool(
      'Used tool: Edit',
      '{"file_path":"/tmp/lib/main.dart","old_string":"a","new_string":"b"}',
    );
    expect(editSummary.title, 'Edited main.dart');

    final bashSummary = PermissionSummary.summarizeTool(
      'Used tool: Bash',
      '{"command":"flutter test test/widget_test.dart"}',
    );
    expect(bashSummary.title, 'Run tests');

    final bashCustom = PermissionSummary.summarizeTool(
      'Used tool: Bash',
      '{"command":"ls -la packages/","description":"List packages directory"}',
    );
    expect(bashCustom.title, 'List packages directory');
  });

  testWidgets(
    'ConversationPanel shows separate Model & Level dropdowns and turn status',
    (tester) async {
      final store = WorkspaceStore(
        HostClient(Uri.parse('ws://127.0.0.1:1/ws')),
      );
      final now = DateTime.now().toUtc();
      store.projects.value = [
        Project(
          id: 'p1',
          name: 'Demo',
          rootPath: '/tmp/demo',
          createdAt: now,
          updatedAt: now,
        ),
      ];
      store.selectedProjectId.value = 'p1';
      store.conversationsByProject.value = {
        'p1': [
          Conversation(
            id: 'c1',
            projectId: 'p1',
            title: 'Test Conv',
            provider: ProviderKind.claudeCode,
            model: 'sonnet',
            effort: 'medium',
            createdAt: now,
            updatedAt: now,
          ),
        ],
      };
      store.selectedConversationId.value = 'c1';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ConversationPanel(store: store, onReviewChanges: () {}),
          ),
        ),
      );

      expect(find.text('Claude Sonnet 5.5'), findsOneWidget);
      expect(find.text('Medium'), findsOneWidget);

      store.handleAgentDelta({
        'conversationId': 'c1',
        'status': 'working',
        'done': false,
      });
      await tester.pump();
      expect(find.text('Thinking...'), findsOneWidget);
      expect(find.text('Agent is thinking and working...'), findsOneWidget);

      store.handleAgentDelta({
        'conversationId': 'c1',
        'status': 'completed',
        'text': 'Finished.',
        'done': true,
        'turnChangedFiles': [
          {
            'path': 'lib/app.dart',
            'status': 'M',
            'additions': 5,
            'deletions': 1,
          },
        ],
      });
      await tester.pump();
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Agent is thinking and working...'), findsNothing);
      expect(find.text('Changed Files on This Turn (1)'), findsOneWidget);
      expect(find.text('lib/app.dart'), findsOneWidget);
      expect(find.text('Review'), findsOneWidget);

      // Permission card shows summary title, Allow Once, Allow Always
      store.pendingPermissions.value = [
        const PendingPermission(
          requestId: 'req-1',
          conversationId: 'c1',
          toolName: 'bash',
          description: 'git merge fix/high-severity',
        ),
      ];
      await tester.pump();
      expect(find.text('Merge Git branch'), findsOneWidget);
      expect(find.text('Allow Once'), findsOneWidget);
      expect(find.text('Allow Always'), findsOneWidget);

      await tester.tap(find.text('Allow Always'));
      await tester.pump();
      expect(store.autoApproveConversations.value.contains('c1'), isTrue);
      expect(store.pendingPermissions.value, isEmpty);
    },
  );

  testWidgets('DeclarativeModuleForm renders Flutter devices dropdown', (
    tester,
  ) async {
    const module = DevelopmentModuleDefinition(
      id: 'flutter',
      name: 'Flutter',
      description: 'Flutter runner',
      supportedActions: ['run'],
      fields: [
        ModuleFieldSchema(
          key: 'targetDevice',
          label: 'Target Device ID',
          type: ModuleFieldType.text,
          defaultValue: 'macos',
        ),
      ],
    );
    const devices = [
      TargetDeviceInfo(
        id: 'macos',
        name: 'macOS',
        targetPlatform: 'darwin',
        isEmulator: false,
      ),
      TargetDeviceInfo(
        id: 'chrome',
        name: 'Chrome',
        targetPlatform: 'web-javascript',
        isEmulator: false,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeclarativeModuleForm(
            module: module,
            devices: devices,
            initialName: 'My Chrome Runner',
            initialValues: const {'targetDevice': 'chrome'},
            onSave: (_, _) {},
          ),
        ),
      ),
    );

    expect(find.text('My Chrome Runner'), findsOneWidget);
    expect(find.text('Chrome (chrome)'), findsOneWidget);
    await tester.tap(find.text('Chrome (chrome)'));
    await tester.pumpAndSettle();
    expect(find.text('macOS (macos)'), findsOneWidget);
  });

  testWidgets(
    'DeclarativeModuleForm preserves saved device when devices empty',
    (tester) async {
      const module = DevelopmentModuleDefinition(
        id: 'flutter',
        name: 'Flutter',
        description: 'Flutter runner',
        supportedActions: ['run'],
        fields: [
          ModuleFieldSchema(
            key: 'targetDevice',
            label: 'Target Device ID',
            type: ModuleFieldType.text,
            defaultValue: 'macos',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DeclarativeModuleForm(
              module: module,
              devices: const [],
              initialValues: const {'targetDevice': 'R5GL72367WL'},
              onSave: (_, _) {},
            ),
          ),
        ),
      );

      expect(find.text('R5GL72367WL'), findsOneWidget);
    },
  );

  testWidgets('ProjectsPanel menu archives and deletes projects', (
    tester,
  ) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    final now = DateTime.now().toUtc();
    store.projects.value = [
      Project(
        id: 'p1',
        name: 'Alpha App',
        rootPath: '/tmp/alpha',
        createdAt: now,
        updatedAt: now,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProjectsPanel(store: store)),
      ),
    );

    expect(find.text('Alpha App'), findsOneWidget);
    await tester.tap(find.byTooltip('Project Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();

    expect(find.text('Alpha App'), findsNothing);
    await tester.tap(find.byTooltip('Show Archived'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha App'), findsOneWidget);

    await tester.tap(find.byTooltip('Project Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Alpha App'), findsNothing);
    expect(store.projects.value, isEmpty);
  });

  testWidgets('RunnerPanel saves and displays --dart-define-from-file', (
    tester,
  ) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    final now = DateTime.now().toUtc();
    store.projects.value = [
      Project(
        id: 'p1',
        name: 'News',
        rootPath: '/tmp/news',
        createdAt: now,
        updatedAt: now,
      ),
    ];
    store.selectedProjectId.value = 'p1';
    store.modules.value = const [
      DevelopmentModuleDefinition(
        id: 'flutter',
        name: 'Flutter',
        description: 'Flutter runner',
        supportedActions: ['run'],
        fields: [
          ModuleFieldSchema(
            key: 'targetDevice',
            label: 'Target Device ID',
            type: ModuleFieldType.text,
            defaultValue: 'macos',
          ),
          ModuleFieldSchema(
            key: 'entryPoint',
            label: 'Entry Point',
            type: ModuleFieldType.filePath,
            defaultValue: 'lib/main.dart',
          ),
          ModuleFieldSchema(
            key: 'mode',
            label: 'Build Mode',
            type: ModuleFieldType.select,
            defaultValue: 'debug',
            options: ['debug', 'profile', 'release'],
          ),
          ModuleFieldSchema(
            key: 'dartDefines',
            label: 'Dart Defines',
            type: ModuleFieldType.argumentList,
          ),
        ],
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RunnerPanel(store: store)),
      ),
    );

    await tester.tap(find.text('New Runner'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, ''),
      '--dart-define-from-file=env/currents.env',
    );
    await tester.tap(find.text('Save Runner'));
    await tester.pumpAndSettle();

    final saved = store.runnersByProject.value['p1']!.single;
    expect(
      saved.arguments,
      contains('--dart-define-from-file=env/currents.env'),
    );
    expect(
      find.textContaining('--dart-define-from-file=env/currents.env'),
      findsOneWidget,
    );
  });

  testWidgets(
    'ChangedFilesPanel stages files with comment and shows Commit bar',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final store = WorkspaceStore(
        HostClient(Uri.parse('ws://127.0.0.1:1/ws')),
      );
      final now = DateTime.now().toUtc();
      store.projects.value = [
        Project(
          id: 'p1',
          name: 'CodeFusion',
          rootPath: '/tmp/cf',
          createdAt: now,
          updatedAt: now,
        ),
      ];
      store.selectedProjectId.value = 'p1';
      store.changedFiles.value = const [
        GitChangedFile(
          path: 'lib/main.dart',
          status: 'M',
          additions: 4,
          deletions: 1,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChangedFilesPanel(store: store, onFileSelected: () {}),
          ),
        ),
      );

      expect(find.text('Commit (0 staged)'), findsOneWidget);
      await tester.tap(find.byTooltip('Stage with Comment'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Note to add to commit message...'),
        'Update main entrypoint',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Stage'));
      await tester.pumpAndSettle();

      // No Host, so git staged nothing: the lists must not pretend it did.
      expect(store.stagedFilePaths.value, isEmpty);
      expect(find.text('Changes (1)'), findsOneWidget);
      expect(find.text('Commit (0 staged)'), findsOneWidget);
      expect(find.text('Update main entrypoint'), findsOneWidget);

      // What git reports as staged is what the Staged list shows.
      store.stagedFilePaths.value = {'lib/main.dart'};
      await tester.pumpAndSettle();
      expect(find.text('Staged Files (1)'), findsOneWidget);
      expect(find.text('Changes (0)'), findsOneWidget);
      expect(find.text('Commit (1 staged)'), findsOneWidget);
    },
  );

  testWidgets('a partly staged file is listed under Changes and Staged', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    store.changedFiles.value = const [
      GitChangedFile(
        path: 'lib/both.dart',
        status: 'M',
        additions: 2,
        deletions: 0,
      ),
      GitChangedFile(
        path: 'lib/staged_only.dart',
        status: 'M',
        additions: 1,
        deletions: 0,
      ),
    ];
    store.stagedFilePaths.value = {'lib/both.dart', 'lib/staged_only.dart'};
    store.partiallyStagedPaths.value = {'lib/both.dart'};

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChangedFilesPanel(store: store, onFileSelected: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Changes (1)'), findsOneWidget);
    expect(find.text('Staged Files (2)'), findsOneWidget);
    expect(find.text('both.dart'), findsNWidgets(2));
    expect(find.text('staged_only.dart'), findsOneWidget);
  });

  testWidgets('GitFileTreeList stages nested subfolders from parent folder', (
    tester,
  ) async {
    final staged = <List<String>>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GitFileTreeList(
            files: const [
              GitChangedFile(
                path: 'macos/Runner/AppDelegate.swift',
                status: '?',
                additions: 10,
                deletions: 0,
              ),
              GitChangedFile(
                path: 'macos/Runner.xcodeproj/project.pbxproj',
                status: '?',
                additions: 20,
                deletions: 0,
              ),
            ],
            selectedPath: null,
            reviewedPaths: const {},
            collapsedDirs: const {},
            treeMode: true,
            isStagedSection: false,
            emptyText: 'Empty',
            onToggleDir: (_) {},
            onSelectFile: (_) {},
            onToggleStage: staged.add,
          ),
        ),
      ),
    );

    expect(find.text('macos'), findsOneWidget);
    expect(find.text('Runner'), findsOneWidget);
    await tester.tap(find.byTooltip('Stage folder').first);
    await tester.pump();
    expect(
      staged.single,
      containsAll([
        'macos/Runner/AppDelegate.swift',
        'macos/Runner.xcodeproj/project.pbxproj',
      ]),
    );
  });
}
