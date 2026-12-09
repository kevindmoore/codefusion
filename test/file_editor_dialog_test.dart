import 'package:codefusion/features/files/file_editor_dialog.dart';
import 'package:codefusion/features/git/git_file_tree_list.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

/// Holds one file in memory and answers `fs.readText` / `fs.writeText`
/// like the Host does, conflict check included.
class _FakeHost extends HostClient {
  _FakeHost(this.content, {this.error})
    : super(Uri.parse('ws://127.0.0.1:1/ws'));

  String content;
  int modifiedMs = 1000;
  String? error;
  final writes = <Map<String, Object?>>[];

  /// Simulates an agent saving the file while the editor is open.
  void changeOnDisk(String text) {
    content = text;
    modifiedMs++;
  }

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async {
    switch (method) {
      case HostMethods.fsReadText:
        if (error != null) return {'error': error};
        return {'content': content, 'modifiedMs': modifiedMs, 'crlf': false};
      case HostMethods.fsWriteText:
        writes.add(payload);
        if (payload['force'] != true &&
            payload['expectedModifiedMs'] != modifiedMs) {
          return {'saved': false, 'conflict': true, 'modifiedMs': modifiedMs};
        }
        content = payload['content']! as String;
        modifiedMs++;
        return {'saved': true, 'modifiedMs': modifiedMs};
    }
    throw UnsupportedError(method);
  }
}

/// Opens the editor from a button and records what it returned.
Future<List<bool?>> _open(
  WidgetTester tester,
  _FakeHost host, {
  bool edit = true,
}) async {
  final results = <bool?>[];
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(
              await showDialog<bool>(
                context: context,
                builder: (_) => FileEditorDialog(
                  client: host,
                  absolutePath: '/proj/lib/a.dart',
                  displayPath: 'lib/a.dart',
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  if (edit && find.text("Edit").evaluate().isNotEmpty) {
    await tester.tap(find.text("Edit"));
    await tester.pumpAndSettle();
  }
  return results;
}

Finder get _field => find.byKey(const ValueKey('file-editor-field'));

FilledButton _saveButton(WidgetTester tester) => tester.widget<FilledButton>(
  find.ancestor(of: find.text('Save'), matching: find.byType(FilledButton)),
);

void main() {
  testWidgets('shows the file, saves the edit and closes', (tester) async {
    final host = _FakeHost('void main() {}\n');
    final results = await _open(tester, host);

    expect(find.text('lib/a.dart'), findsOneWidget);
    expect(find.text('void main() {}\n'), findsOneWidget);
    // Nothing to save yet.
    expect(_saveButton(tester).onPressed, isNull);

    await tester.enterText(_field, 'void main() { print(1); }\n');
    await tester.pump();
    expect(find.text('● Unsaved'), findsOneWidget);
    expect(_saveButton(tester).onPressed, isNotNull);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(host.content, 'void main() { print(1); }\n');
    expect(host.writes.single['filePath'], '/proj/lib/a.dart');
    expect(find.byType(FileEditorDialog), findsNothing);
    expect(results, [true]);
  });

  testWidgets('Cmd+S saves', (tester) async {
    final host = _FakeHost('a');
    final results = await _open(tester, host);
    await tester.enterText(_field, 'b');
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(host.content, 'b');
    expect(results, [true]);
  });

  testWidgets("opens read-only; Edit makes it editable", (tester) async {
    final host = _FakeHost("hello\nworld\n");
    await _open(tester, host, edit: false);
    expect(find.byKey(const ValueKey("file-viewer")), findsOneWidget);
    expect(_field, findsNothing);
    expect(find.text("hello\nworld\n"), findsOneWidget);
    expect(find.text("1\n2"), findsOneWidget);
    expect(find.text("Save"), findsNothing);

    await tester.tap(find.text("Edit"));
    await tester.pumpAndSettle();
    expect(_field, findsOneWidget);
    expect(find.text("Save"), findsOneWidget);
  });

  testWidgets(
    "Close in view mode closes; Cancel while editing returns to view",
    (tester) async {
      final host = _FakeHost("a");
      final results = await _open(tester, host);
      await tester.tap(find.text("Cancel"));
      await tester.pumpAndSettle();
      expect(find.byType(FileEditorDialog), findsOneWidget);
      expect(find.byKey(const ValueKey("file-viewer")), findsOneWidget);
      await tester.tap(find.text("Close"));
      await tester.pumpAndSettle();
      expect(find.byType(FileEditorDialog), findsNothing);
      expect(host.writes, isEmpty);
      expect(results, [false]);
    },
  );

  testWidgets('cancel with edits asks before discarding them', (tester) async {
    final host = _FakeHost('a');
    final results = await _open(tester, host);
    await tester.enterText(_field, 'changed');
    await tester.pump();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);

    // Keep editing: the text is still there.
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('changed'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Discard"));
    await tester.pumpAndSettle();
    // Back to viewing the untouched file.
    expect(find.byKey(const ValueKey("file-viewer")), findsOneWidget);
    expect(find.text("a"), findsOneWidget);
    expect(host.content, "a");
    expect(results, isEmpty);
  });

  testWidgets('a file changed on disk asks before overwriting it', (
    tester,
  ) async {
    final host = _FakeHost('original');
    final results = await _open(tester, host);
    await tester.enterText(_field, 'mine');
    await tester.pump();
    host.changeOnDisk('from the agent');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('File changed on disk'), findsOneWidget);
    expect(host.content, 'from the agent');

    await tester.tap(find.text('Overwrite'));
    await tester.pumpAndSettle();
    expect(host.content, 'mine');
    expect(results, [true]);
  });

  testWidgets('a conflict can reload the newer file instead', (tester) async {
    final host = _FakeHost('original');
    await _open(tester, host);
    await tester.enterText(_field, 'mine');
    await tester.pump();
    host.changeOnDisk('from the agent');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard mine & reload'));
    await tester.pumpAndSettle();
    expect(find.text('from the agent'), findsOneWidget);
    expect(find.text('● Unsaved'), findsNothing);
    expect(host.content, 'from the agent');
  });

  testWidgets('a file that cannot be edited says why', (tester) async {
    final host = _FakeHost(
      '',
      error: 'This looks like a binary file, so it cannot be edited.',
    );
    await _open(tester, host);
    expect(find.textContaining('binary file'), findsOneWidget);
    expect(_field, findsNothing);
    final edit = tester.widget<FilledButton>(
      find.ancestor(of: find.text("Edit"), matching: find.byType(FilledButton)),
    );
    expect(edit.onPressed, isNull);
  });

  testWidgets(
    'changed-file rows offer Open in the editor and Edit, not for deleted',
    (tester) async {
      final edited = <String>[];
      final opened = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GitFileTreeList(
              externalEditorName: 'Zed',
              onOpenExternal: opened.add,
              files: const [
                GitChangedFile(
                  path: 'lib/a.dart',
                  status: 'M',
                  additions: 1,
                  deletions: 0,
                ),
                GitChangedFile(
                  path: 'lib/gone.dart',
                  status: 'D',
                  additions: 0,
                  deletions: 3,
                ),
              ],
              selectedPath: null,
              reviewedPaths: const {},
              collapsedDirs: const {},
              treeMode: false,
              isStagedSection: false,
              emptyText: '',
              onToggleDir: (_) {},
              onSelectFile: (_) {},
              onToggleStage: (_) {},
              onEditFile: edited.add,
            ),
          ),
        ),
      );
      final editButtons = find.byTooltip('Quick Edit in CodeFusion');
      expect(editButtons, findsOneWidget);
      await tester.tap(editButtons, warnIfMissed: false);
      await tester.pump();
      expect(edited, ['lib/a.dart']);

      final open = find.byTooltip('Open in Zed');
      expect(open, findsOneWidget);
      await tester.tap(open, warnIfMissed: false);
      await tester.pump();
      expect(opened, ['lib/a.dart']);
    },
  );
}
