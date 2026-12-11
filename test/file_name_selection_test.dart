import 'dart:io';

import 'package:codefusion/features/conversation/chat_display_items.dart';
import 'package:codefusion/features/conversation/file_reference.dart';
import 'package:codefusion/features/conversation/read_group_tile.dart';
import 'package:codefusion/features/conversation/turn_changed_files_card.dart';
import 'package:codefusion/features/files/file_explorer_panel.dart';
import 'package:codefusion/features/git/git_file_tree_list.dart';
import 'package:codefusion/features/git/graphical_diff_viewer.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

void main() {
  late List<String> clipboard;

  void captureClipboard(WidgetTester tester) {
    clipboard = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }

  testWidgets('TurnChangedFilesCard copies full file path without opening', (
    tester,
  ) async {
    captureClipboard(tester);
    var reviewed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TurnChangedFilesCard(
            files: const [
              GitChangedFile(
                path: 'lib/features/git/git_commit_bar.dart',
                status: 'M',
                additions: 10,
                deletions: 2,
              ),
            ],
            onReviewAll: () {},
            onReviewFile: (_) => reviewed++,
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip(FileReference.copyTooltip));
    await tester.pump();

    expect(clipboard, ['lib/features/git/git_commit_bar.dart']);
    expect(reviewed, 0);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('ReadGroupTile copies full file path when expanded', (
    tester,
  ) async {
    captureClipboard(tester);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ReadGroupTile(
            group: ReadGroupItem(
              id: 'r1',
              entries: [],
              paths: ['services/host/lib/src/git_engine.dart'],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Read 1 file'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(FileReference.copyTooltip));
    await tester.pump();

    expect(clipboard, ['services/host/lib/src/git_engine.dart']);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('GitFileTreeList copies file path from row actions', (
    tester,
  ) async {
    captureClipboard(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GitFileTreeList(
            files: const [
              GitChangedFile(
                path: 'lib/main.dart',
                status: 'M',
                additions: 1,
                deletions: 0,
              ),
            ],
            selectedPath: 'lib/main.dart',
            reviewedPaths: const {},
            collapsedDirs: const {},
            treeMode: false,
            isStagedSection: false,
            emptyText: 'None',
            onToggleDir: (_) {},
            onSelectFile: (_) {},
            onToggleStage: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip(FileReference.copyTooltip));
    await tester.pump();

    expect(clipboard, ['lib/main.dart']);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('GraphicalDiffViewer header path is selectable and copyable', (
    tester,
  ) async {
    captureClipboard(tester);
    final store = WorkspaceStore(FakeHostClient(connected: false));
    addTearDown(store.dispose);
    store.selectedChangedFilePath.value = 'lib/app/app_theme.dart';
    store.changedFiles.value = const [
      GitChangedFile(
        path: 'lib/app/app_theme.dart',
        status: 'M',
        additions: 2,
        deletions: 1,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: GraphicalDiffViewer(store: store)),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(SelectableText, 'lib/app/app_theme.dart'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip(FileReference.copyTooltip));
    await tester.pump();
    expect(clipboard, ['lib/app/app_theme.dart']);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('FileExplorerPanel makes file path and source selectable', (
    tester,
  ) async {
    captureClipboard(tester);
    final dir = Directory.systemTemp.createTempSync('cf_files_sel_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}${Platform.pathSeparator}sample.dart')
      ..writeAsStringSync('void main() {}\n');

    final store = WorkspaceStore(FakeHostClient(connected: false));
    addTearDown(store.dispose);
    store.projects.value = [
      Project(
        id: 'p1',
        name: 'Demo',
        rootPath: dir.path,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    ];
    store.selectedProjectId.value = 'p1';

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: FileExplorerPanel(store: store)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('sample.dart'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(SelectableText, file.path), findsOneWidget);
    expect(find.byType(SelectionArea), findsOneWidget);

    await tester.tap(find.byTooltip(FileReference.copyTooltip));
    await tester.pump();
    expect(clipboard, [file.path]);
    await tester.pump(const Duration(seconds: 2));
  });
}
