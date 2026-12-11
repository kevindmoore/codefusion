import 'package:codefusion/features/git/changed_files_panel.dart';
import 'package:codefusion/features/git/git_commit_bar.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'the phone keyboard does not take focus from the commit message',
    (tester) async {
      tester.view.physicalSize = const Size(420, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final store = WorkspaceStore(
        HostClient(Uri.parse('ws://127.0.0.1:1/ws')),
      );
      store.changedFiles.value = const [
        GitChangedFile(
          path: 'lib/a.dart',
          status: 'M',
          additions: 1,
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
      await tester.pump();

      bool scrollingLayout() => find
          .ancestor(
            of: find.byType(GitCommitBar),
            matching: find.byType(SingleChildScrollView),
          )
          .evaluate()
          .isNotEmpty;
      final field = find.descendant(
        of: find.byType(GitCommitBar),
        matching: find.byType(EditableText),
      );
      final tallLayout = !scrollingLayout();

      await tester.tap(field);
      await tester.pump();
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);

      // The keyboard opens and the panel gets much shorter.
      tester.view.viewInsets = const FakeViewPadding(bottom: 800);
      await tester.pumpAndSettle();

      // The short layout really was used, so the bar did move between trees.
      expect(tallLayout && scrollingLayout(), isTrue);
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      await tester.enterText(field, 'Fix login');
      expect(store.commitDraftMessage.value, 'Fix login');
    },
  );
}
