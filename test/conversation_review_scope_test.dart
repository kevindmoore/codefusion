import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/git/changed_files_panel.dart';
import 'package:codefusion/features/git/graphical_diff_viewer.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

const _turnFile = GitChangedFile(
  path: 'lib/turn.dart',
  status: 'M',
  additions: 1,
  deletions: 0,
);
const _otherFile = GitChangedFile(
  path: 'lib/other.dart',
  status: 'M',
  additions: 4,
  deletions: 2,
);
const _stagedOther = GitChangedFile(
  path: 'lib/staged_other.dart',
  status: 'M',
  additions: 1,
  deletions: 1,
);

void main() {
  diffViewerTests();
  testWidgets('a turn review lists only that turn\'s files, staged included', (
    tester,
  ) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    store.changedFiles.value = const [_turnFile, _otherFile, _stagedOther];
    store.stagedFilePaths.value = {_stagedOther.path};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChangedFilesPanel(store: store, onFileSelected: () {}),
        ),
      ),
    );
    expect(find.text('staged_other.dart'), findsOneWidget);

    store.turnFileFilter.value = {_turnFile.path};
    await tester.pump();
    expect(find.text('turn.dart'), findsOneWidget);
    expect(find.text('other.dart'), findsNothing);
    expect(find.text('staged_other.dart'), findsNothing);
  });

  group('conversation Review Changes', () {
    setUp(() async {
      await getIt.reset();
      configureDependencies();
    });

    Future<WorkspaceStore> pumpApp(
      WidgetTester tester,
      List<GitChangedFile> turnFiles,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final store = getIt<WorkspaceStore>();
      final now = DateTime.now().toUtc();
      store.projects.value = [
        Project(
          id: 'p1',
          name: 'Sample',
          rootPath: '/tmp/sample',
          createdAt: now,
          updatedAt: now,
        ),
      ];
      store.conversationsByProject.value = {
        'p1': [
          Conversation(
            id: 'c1',
            projectId: 'p1',
            title: 'Turn',
            createdAt: now,
            updatedAt: now,
          ),
        ],
      };
      store.selectedProjectId.value = 'p1';
      store.selectedConversationId.value = 'c1';
      store.changedFiles.value = const [_turnFile, _otherFile];
      store.turnChangedFilesByConversation.value = {
        if (turnFiles.isNotEmpty) 'c1': turnFiles,
      };
      await tester.pumpWidget(const App());
      await tester.pumpAndSettle();
      return store;
    }

    testWidgets('shows only the last turn\'s files', (tester) async {
      final store = await pumpApp(tester, const [_turnFile]);
      await tester.tap(find.text('Review Changes'));
      await tester.pumpAndSettle();
      expect(store.turnFileFilter.value, {_turnFile.path});
    });

    testWidgets('one file picked in the turn card opens it among all the '
        'turn\'s files', (tester) async {
      final store = await pumpApp(tester, const [_turnFile, _otherFile]);
      await tester.tap(find.text(_otherFile.path));
      await tester.pumpAndSettle();
      expect(store.turnFileFilter.value, {_turnFile.path, _otherFile.path});
      expect(store.selectedChangedFilePath.value, _otherFile.path);
      expect(find.text('Turn files (2)'), findsOneWidget);
    });

    testWidgets('a turn that changed nothing shows no files, not all', (
      tester,
    ) async {
      final store = await pumpApp(tester, const []);
      store.handleAgentDelta({
        'conversationId': 'c1',
        'status': 'completed',
        'done': true,
        'turnChangedFiles': <Object?>[],
      });
      await tester.pump();
      expect(store.turnChangedFilesByConversation.value['c1'], isEmpty);

      await tester.tap(find.text('Review Changes'));
      await tester.pumpAndSettle();
      expect(store.turnFileFilter.value, isEmpty);
      expect(find.text('other.dart'), findsNothing);
      expect(find.text('Turn files (0)'), findsOneWidget);
    });

    testWidgets('with unknown turn files, shows every change', (tester) async {
      final store = await pumpApp(tester, const []);
      store.turnFileFilter.value = {'stale.dart'};
      await tester.tap(find.text('Review Changes'));
      await tester.pumpAndSettle();
      expect(store.turnFileFilter.value, isNull);
    });
  });
}

void diffViewerTests() {
  testWidgets('the Diff Viewer tabs list only the turn\'s files', (
    tester,
  ) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    store.changedFiles.value = const [_turnFile, _otherFile, _stagedOther];
    store.selectedChangedFilePath.value = _turnFile.path;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: GraphicalDiffViewer(store: store)),
      ),
    );
    await tester.pump();
    expect(find.text('turn.dart'), findsWidgets);
    expect(find.text('other.dart'), findsOneWidget);

    // The strip needs two files to show; give the turn a second one.
    store.turnFileFilter.value = {_turnFile.path, _otherFile.path};
    await tester.pump();
    expect(find.text('other.dart'), findsOneWidget);
    expect(find.text('staged_other.dart'), findsNothing);
    expect(find.text('1 / 2'), findsOneWidget);
  });

  test('reviewing a turn that changed nothing clears the shown diff', () async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    store.selectedChangedFilePath.value = _otherFile.path;
    await store.reviewTurnFiles(const []);
    expect(store.selectedChangedFilePath.value, isNull);
  });
}
