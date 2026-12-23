import 'package:codefusion/features/git/graphical_diff_viewer.dart';
import 'package:codefusion/features/git/review_comment_dialog.dart';
import 'package:codefusion/features/home/state/workspace_message_queue.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

const _a = GitChangedFile(
  path: 'lib/a.dart',
  status: 'M',
  additions: 1,
  deletions: 1,
);
const _b = GitChangedFile(
  path: 'lib/b.dart',
  status: 'M',
  additions: 1,
  deletions: 0,
);

// Old line 5 is removed and new line 5 added: the same number on both sides.
const _hunk = DiffHunk(
  header: '@@ -4,2 +4,2 @@',
  oldStart: 4,
  oldCount: 2,
  newStart: 4,
  newCount: 2,
  lines: [
    DiffLine(
      kind: DiffLineKind.context,
      content: 'void main() {',
      oldLineNumber: 4,
      newLineNumber: 4,
    ),
    DiffLine(
      kind: DiffLineKind.delete,
      content: '  final old = 1;',
      oldLineNumber: 5,
    ),
    DiffLine(
      kind: DiffLineKind.add,
      content: '  final fresh = 2;',
      newLineNumber: 5,
    ),
  ],
);

WorkspaceStore _store() {
  final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
  store.changedFiles.value = const [_a, _b];
  store.hunksByFile.value = {
    _a.path: const [_hunk],
  };
  store.selectedChangedFilePath.value = _a.path;
  store.selectedConversationId.value = 'c1';
  return store;
}

Future<void> _pump(WidgetTester tester, WorkspaceStore store) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: GraphicalDiffViewer(store: store)),
    ),
  );
  await tester.pump();
}

Future<void> _hover(WidgetTester tester, Finder target) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(target));
  await tester.pump();
}

void main() {
  group('ReviewComment', () {
    test('a deleted line and an added line with the same number stay '
        'apart', () {
      final added = ReviewComment(
        id: '1',
        filePath: 'a',
        lineNumber: 5,
        text: 't',
        createdAt: DateTime.utc(2026),
      );
      final removed = ReviewComment(
        id: '2',
        filePath: 'a',
        lineNumber: 5,
        text: 't',
        createdAt: DateTime.utc(2026),
        deleted: true,
      );
      expect(added.isOn(newLine: 5), isTrue);
      expect(added.isOn(oldLine: 5), isFalse);
      expect(removed.isOn(oldLine: 5), isTrue);
      expect(removed.isOn(newLine: 5), isFalse);
      // A context line has both numbers; only new-side comments sit there.
      expect(added.isOn(newLine: 5, oldLine: 5), isTrue);
      expect(removed.isOn(newLine: 5, oldLine: 5), isFalse);
      expect(removed.lineLabel, 'L5 (deleted)');
    });

    test('the message quotes the code and says which lines were '
        'deleted', () {
      final message = ReviewComment.message([
        ReviewComment(
          id: '1',
          filePath: 'lib/a.dart',
          lineNumber: 5,
          text: 'Why was this removed?',
          createdAt: DateTime.utc(2026),
          deleted: true,
          lineText: '  final old = 1;',
        ),
        ReviewComment(
          id: '2',
          filePath: 'lib/b.dart',
          lineNumber: 9,
          text: 'Rename this.',
          createdAt: DateTime.utc(2026),
        ),
      ]);
      expect(message, startsWith('Review comments on your changes.'));
      expect(message, contains('change code only where a comment asks'));
      expect(
        message,
        contains(
          'lib/a.dart, deleted line 5 of the old file\n'
          '> final old = 1;\n'
          'Why was this removed?',
        ),
      );
      expect(message, contains('lib/b.dart:9\nRename this.'));
    });
  });

  group('store', () {
    test('edits, removes, and sends every file\'s comments as one '
        'message, then clears them', () async {
      final store = _store();
      store.addReviewComment(filePath: _b.path, lineNumber: 2, text: 'B');
      store.addReviewComment(filePath: _a.path, lineNumber: 9, text: 'A9');
      store.addReviewComment(
        filePath: _a.path,
        lineNumber: 5,
        text: 'A5',
        deleted: true,
        lineText: 'x',
      );
      final a9 = store.reviewCommentsByFile.value[_a.path]!.first;
      store.updateReviewComment(a9, 'A9 edited');
      expect(store.reviewCommentsFor([_a.path, _b.path]).map((c) => c.text), [
        'A5',
        'A9 edited',
        'B',
      ]);

      store.removeReviewComment(store.reviewCommentsFor([_b.path]).single);
      expect(store.reviewCommentsByFile.value.containsKey(_b.path), isFalse);

      store.addReviewComment(
        filePath: 'lib/elsewhere.dart',
        lineNumber: 1,
        text: 'kept',
      );
      expect(await store.sendReviewComments([_a.path, _b.path]), 2);
      final queued = store.queuedMessages('c1').single;
      expect(queued.indexOf('A5'), lessThan(queued.indexOf('A9 edited')));
      expect(store.reviewCommentsByFile.value.keys, ['lib/elsewhere.dart']);
    });

    test('nothing is sent or cleared without a conversation', () async {
      final store = _store()..selectedConversationId.value = null;
      store.addReviewComment(filePath: _a.path, lineNumber: 5, text: 'A');
      expect(await store.sendReviewComments([_a.path]), 0);
      expect(store.reviewCommentsFor([_a.path]), hasLength(1));
    });
  });

  group('Diff Viewer', () {
    testWidgets('hovering a deleted line offers a comment that lands on '
        'that line only', (tester) async {
      final store = _store();
      await _pump(tester, store);
      expect(find.byTooltip('Comment on this line'), findsNothing);

      await _hover(tester, find.text('  final old = 1;'));
      expect(find.byTooltip('Comment on this line'), findsOneWidget);
      await tester.tap(find.byTooltip('Comment on this line'));
      await tester.pumpAndSettle();
      expect(find.text('Comment on a.dart L5 (deleted)'), findsOneWidget);
      // The dialog quotes the line.
      expect(find.text('final old = 1;'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('review-comment-field')),
        'Why was this removed?',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final c = store.reviewCommentsFor([_a.path]).single;
      expect(c.deleted, isTrue);
      expect(c.lineNumber, 5);
      expect(c.lineText, '  final old = 1;');
      // Shown once, under the deleted line, not the added line 5.
      expect(find.text('L5 (deleted): Why was this removed?'), findsOneWidget);
      expect(find.text('Send Comments (1)'), findsOneWidget);
    });

    for (final screenWidth in [1400.0, 360.0]) {
      testWidgets('long text never widens the comment dialog '
          '(${screenWidth.toInt()} wide)', (tester) async {
        tester.view.physicalSize = Size(screenWidth, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        final long = List.filled(80, 'averyveryverylongword').join(' ');
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => ReviewCommentDialog.show(
                    context,
                    title: 'Comment on ${'x' * 300}.dart L5',
                    line: DiffLine(
                      kind: DiffLineKind.add,
                      content: 'final s = "${'y' * 400}";',
                      newLineNumber: 5,
                    ),
                    initialText: long,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('review-comment-field')),
          '$long $long',
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        // The visible card; the AlertDialog widget itself fills the screen.
        final dialog = tester.getRect(
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(dialog.left, greaterThanOrEqualTo(0));
        expect(dialog.right, lessThanOrEqualTo(screenWidth));
        // Content width plus the dialog's own padding.
        expect(dialog.width, lessThanOrEqualTo(480 + 2 * 24 + 1));
      });
    }

    testWidgets('a comment can be edited and deleted', (tester) async {
      final store = _store();
      store.addReviewComment(filePath: _a.path, lineNumber: 5, text: 'First');
      await _pump(tester, store);
      expect(find.text('L5: First'), findsOneWidget);

      await tester.tap(find.byTooltip('Edit Comment'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Comment on a.dart L5'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('review-comment-field')),
        'Second',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('L5: Second'), findsOneWidget);
      expect(store.reviewCommentsFor([_a.path]), hasLength(1));

      await tester.tap(find.byTooltip('Delete Comment'));
      await tester.pump();
      expect(find.text('L5: Second'), findsNothing);
      expect(find.textContaining('Send Comments'), findsNothing);
    });

    testWidgets('Send counts and sends comments on every listed file', (
      tester,
    ) async {
      final store = _store();
      store.addReviewComment(filePath: _a.path, lineNumber: 4, text: 'A');
      store.addReviewComment(filePath: _b.path, lineNumber: 1, text: 'B');
      await _pump(tester, store);

      await tester.tap(find.text('Send Comments (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Sent 2 comments to the agent'), findsOneWidget);
      expect(store.queuedMessages('c1').single, contains('lib/b.dart:1\nB'));
      expect(find.textContaining('Send Comments'), findsNothing);
      // The snackbar goes away on its own.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Sent 2 comments to the agent'), findsNothing);
    });

    testWidgets('without a conversation, Send says so and keeps the '
        'comments', (tester) async {
      final store = _store()..selectedConversationId.value = null;
      store.addReviewComment(filePath: _a.path, lineNumber: 4, text: 'A');
      await _pump(tester, store);
      await tester.tap(find.text('Send Comments (1)'));
      await tester.pumpAndSettle();
      expect(
        find.text('Open a conversation to send comments to.'),
        findsOneWidget,
      );
      expect(store.reviewCommentsFor([_a.path]), hasLength(1));
    });
  });
}
