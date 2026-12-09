import 'package:codefusion/features/git/changed_files_panel.dart';
import 'package:codefusion/features/git/git_file_tree_list.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

void main() {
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
