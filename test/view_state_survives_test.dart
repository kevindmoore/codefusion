import 'dart:io';

import 'package:codefusion/features/files/file_explorer_panel.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

void main() {
  testWidgets('the Files panel keeps its open file and folders when left', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('cf_files_keep_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final sep = Platform.pathSeparator;
    Directory('${dir.path}${sep}lib').createSync();
    File('${dir.path}${sep}lib${sep}inner.dart').writeAsStringSync('// x\n');
    File('${dir.path}${sep}top.dart').writeAsStringSync('const kept = 1;\n');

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

    final showFiles = ValueNotifier(true);
    addTearDown(showFiles.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: showFiles,
            builder: (_, show, _) => show
                ? FileExplorerPanel(store: store)
                : const Text('conversation'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('lib'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('top.dart'));
    await tester.pumpAndSettle();
    expect(find.textContaining('kept', findRichText: true), findsWidgets);

    showFiles.value = false;
    await tester.pumpAndSettle();
    expect(find.text('conversation'), findsOneWidget);
    showFiles.value = true;
    await tester.pumpAndSettle();

    expect(find.text('inner.dart'), findsOneWidget);
    expect(find.textContaining('kept', findRichText: true), findsWidgets);
  });

  test('a refresh reloads the open diff when the file changes', () async {
    final host = _DiffHost();
    final store = WorkspaceStore(host)
      ..projects.value = [
        Project(
          id: 'p1',
          name: 'Demo',
          rootPath: '/work/p1',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      ]
      ..selectedProjectId.value = 'p1';
    addTearDown(store.dispose);

    await store.refreshChangedFiles();
    expect(store.selectedChangedFilePath.value, 'a.dart');
    expect(store.hunksByFile.value['a.dart']!.single.header, 'v1');
    final revision = store.diffRevision.value;

    host.hunkHeader = 'v2';
    await store.refreshChangedFiles();

    expect(store.selectedChangedFilePath.value, 'a.dart');
    expect(store.hunksByFile.value['a.dart']!.single.header, 'v2');
    expect(store.diffRevision.value, revision + 1);
  });
}

class _DiffHost extends FakeHostClient {
  String hunkHeader = 'v1';

  @override
  Future<GitBaseline> captureBaseline({
    required String assignmentId,
    required String repositoryDir,
    required String executionDir,
    String? worktreePath,
  }) async => GitBaseline(
    assignmentId: assignmentId,
    repositoryDir: repositoryDir,
    executionDir: executionDir,
    branch: 'main',
    baseSha: 'abc',
    capturedAt: DateTime.utc(2026),
  );

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async => switch (method) {
    HostMethods.gitGetChanges => {
      'files': [
        const GitChangedFile(
          path: 'a.dart',
          status: 'M',
          additions: 1,
          deletions: 1,
        ).toJson(),
      ],
    },
    HostMethods.gitGetFileDiff => {
      'hunks': [
        DiffHunk(
          header: hunkHeader,
          oldStart: 1,
          oldCount: 1,
          newStart: 1,
          newCount: 1,
        ).toJson(),
      ],
    },
    _ => const {},
  };
}
