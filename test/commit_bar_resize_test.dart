import 'dart:async';

import 'package:codefusion/features/git/changed_files_panel.dart';
import 'package:codefusion/features/git/commit_resize_handle.dart';
import 'package:codefusion/features/git/git_commit_bar.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_host_client.dart';

/// Answers the AI commit message request when the test says so.
class _AiHost extends FakeHostClient {
  /// Made per request: one made in setUp would complete outside the test's
  /// fake clock.
  late Completer<Map<String, Object?>> answer;
  final asked = <Map<String, Object?>>[];

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) {
    if (method != HostMethods.gitSuggestCommitMessage) {
      return super.request(method, payload);
    }
    asked.add(payload);
    answer = Completer();
    return answer.future;
  }
}

void main() {
  late _AiHost host;
  late WorkspaceStore store;

  Future<void> pumpPanel(WidgetTester tester, {double width = 420}) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChangedFilesPanel(store: store, onFileSelected: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    host = _AiHost();
    store = WorkspaceStore(host);
    final now = DateTime.utc(2026);
    store.projects.value = [
      for (final id in ['p1', 'p2'])
        Project(
          id: id,
          name: id,
          rootPath: '/tmp/$id',
          createdAt: now,
          updatedAt: now,
        ),
    ];
    store.selectedProjectId.value = 'p1';
    store.changedFiles.value = const [
      GitChangedFile(
        path: 'lib/a.dart',
        status: 'M',
        additions: 1,
        deletions: 1,
      ),
    ];
  });

  final box = find.descendant(
    of: find.byType(GitCommitBar),
    matching: find.byType(TextField),
  );
  final handle = find.byType(CommitResizeHandle);
  double boxHeight(WidgetTester tester) => tester.getSize(box).height;

  testWidgets('dragging the handle resizes the message box', (tester) async {
    await pumpPanel(tester);
    final before = boxHeight(tester);

    await tester.drag(handle, const Offset(0, -150));
    await tester.pumpAndSettle();
    final bigger = boxHeight(tester);
    expect(bigger, greaterThan(before + 100));

    await tester.drag(handle, const Offset(0, 80));
    await tester.pumpAndSettle();
    expect(boxHeight(tester), lessThan(bigger - 50));
  });

  testWidgets('a huge drag leaves room for the lists and the buttons', (
    tester,
  ) async {
    await pumpPanel(tester, width: 320);
    await tester.drag(handle, const Offset(0, -3000));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(tester.getBottomLeft(find.text('Push')).dy, lessThan(900));
    final max = boxHeight(tester);
    // No dead zone: dragging back works from the size on screen.
    await tester.drag(handle, const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(boxHeight(tester), lessThan(max - 50));
  });

  testWidgets('the staged list shows only when something is staged', (
    tester,
  ) async {
    await pumpPanel(tester);
    expect(find.text('No staged files.'), findsNothing);
    store.stagedFilePaths.value = {'lib/a.dart'};
    await tester.pumpAndSettle();
    expect(find.text('Staged Files (1)'), findsOneWidget);
    await tester.drag(handle, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    store.stagedFilePaths.value = {};
    await tester.pumpAndSettle();
    expect(find.text('Staged Files (1)'), findsNothing);
    expect(find.text('a.dart'), findsOneWidget);
  });

  testWidgets('the size is remembered, and a double-click resets it', (
    tester,
  ) async {
    await pumpPanel(tester);
    final automatic = boxHeight(tester);
    await tester.drag(handle, const Offset(0, -150));
    await tester.pumpAndSettle();
    final dragged = boxHeight(tester);

    await tester.pumpWidget(const SizedBox());
    await pumpPanel(tester);
    expect(boxHeight(tester), dragged);

    await tester.tap(handle);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(handle);
    await tester.pumpAndSettle();
    expect(boxHeight(tester), automatic);
  });

  testWidgets('AI Message fills the box and commits nothing', (tester) async {
    await pumpPanel(tester);
    await tester.enterText(box, 'login');
    await tester.tap(find.text('AI Message'));
    await tester.pump();
    expect(find.text('Writing...'), findsOneWidget);
    expect(host.asked.single, {'executionDir': '/tmp/p1', 'notes': 'login'});

    host.answer.complete({'message': 'Fix login\n\n- Keep the session'});
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(box).controller!.text,
      'Fix login\n\n- Keep the session',
    );
    expect(find.text('AI Message'), findsOneWidget);
  });

  testWidgets('text typed while AI writes is kept', (tester) async {
    await pumpPanel(tester);
    await tester.tap(find.text('AI Message'));
    await tester.pump();
    await tester.enterText(box, 'mine');
    host.answer.complete({'message': 'Fix login'});
    await tester.pumpAndSettle();
    expect(store.commitDraftMessage.value, 'mine\nFix login');
  });

  testWidgets('an answer for a project the user left is dropped', (
    tester,
  ) async {
    await pumpPanel(tester);
    await tester.tap(find.text('AI Message'));
    await tester.pump();
    store.selectedProjectId.value = 'p2';
    host.answer.complete({'message': 'Fix login'});
    await tester.pumpAndSettle();
    expect(store.commitDraftMessage.value, isEmpty);
  });

  testWidgets('a failure is shown and the text stays', (tester) async {
    await pumpPanel(tester);
    await tester.enterText(box, 'mine');
    await tester.tap(find.text('AI Message'));
    await tester.pump();
    host.answer.completeError(StateError('Claude took too long. Try again.'));
    await tester.pumpAndSettle();
    expect(find.text('Claude took too long. Try again.'), findsOneWidget);
    expect(store.commitDraftMessage.value, 'mine');
  });
}
