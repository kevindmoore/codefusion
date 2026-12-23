import 'dart:async';

import 'package:codefusion/features/files/file_edit_session.dart';
import 'package:codefusion/features/files/file_explorer_panel.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

/// A project with two files, read and written like the Host does,
/// including its check that the file did not change since it was read.
class _FilesHost extends FakeHostClient {
  /// [root] and [sep] as a Mac (`/proj`, `/`) or Windows Host sends them.
  _FilesHost({this.root = '/proj', this.sep = '/'});

  final String root;
  final String sep;
  late final files = <String, String>{
    '$root${sep}a.txt': 'alpha\n',
    '$root${sep}b.txt': 'bravo\n',
  };
  late final modified = <String, int>{for (final p in files.keys) p: 1};
  final writes = <String>[];

  /// When set, a read waits for it: a slow Host.
  Completer<void>? readGate;

  /// An agent saving [path] while it is open.
  void changeOnDisk(String path, String text) {
    files[path] = text;
    modified[path] = modified[path]! + 1;
  }

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async {
    final path = payload['filePath'] as String?;
    switch (method) {
      case HostMethods.fsList:
        return {
          'entries': [
            for (final p in files.keys)
              {'path': p, 'name': p.split(sep).last, 'isDir': false},
          ],
        };
      case HostMethods.fsRead:
        return {'lines': files[path]!.split('\n')..removeLast()};
      case HostMethods.fsReadText:
        await readGate?.future;
        return {
          'content': files[path],
          'modifiedMs': modified[path],
          'crlf': false,
        };
      case HostMethods.fsWriteText:
        if (payload['force'] != true &&
            payload['expectedModifiedMs'] != modified[path]) {
          return {'saved': false, 'conflict': true};
        }
        writes.add(path!);
        files[path] = payload['content']! as String;
        modified[path] = modified[path]! + 1;
        return {'saved': true, 'modifiedMs': modified[path]};
    }
    return super.request(method, payload);
  }
}

void main() {
  late _FilesHost host;
  late WorkspaceStore store;

  Future<void> pumpPanel(
    WidgetTester tester, {
    bool showFiles = true,
    double width = 1400,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: showFiles
              ? FileExplorerPanel(store: store)
              : const Text('elsewhere'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final field = find.byKey(const ValueKey('file-editor-field'));

  void useHost(_FilesHost h) {
    host = h;
    store = WorkspaceStore(h);
    store.projects.value = [
      Project(
        id: 'p1',
        name: 'Demo',
        rootPath: h.root,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    ];
    store.selectedProjectId.value = 'p1';
  }

  setUp(() => useHost(_FilesHost()));

  Future<void> editA(WidgetTester tester, String text) async {
    await tester.tap(find.text('a.txt'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(field, text);
    await tester.pump();
  }

  testWidgets('Back with unsaved edits asks first, on a phone-width panel', (
    tester,
  ) async {
    await pumpPanel(tester, width: 500);
    await editA(tester, 'unsaved\n');

    await tester.tap(find.byTooltip('Back to files'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, 'unsaved\n');

    await tester.tap(find.byTooltip('Back to files'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('b.txt'), findsOneWidget);
    expect(store.filesViewFor('/proj').edit, isNull);

    // Nothing left over to ask about when opening another file.
    await tester.tap(find.text('b.txt'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.textContaining('bravo'), findsOneWidget);
  });

  testWidgets('the system back gesture also asks before dropping edits', (
    tester,
  ) async {
    await pumpPanel(tester, width: 500);
    await editA(tester, 'unsaved\n');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, 'unsaved\n');

    // Still on the file, and back works again.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('b.txt'), findsOneWidget);
  });

  testWidgets('a Windows Host path is shown relative to the project', (
    tester,
  ) async {
    useHost(_FilesHost(root: r'C:\proj', sep: r'\'));
    await pumpPanel(tester);
    await editA(tester, 'changed\n');
    await tester.tap(find.text('b.txt'));
    await tester.pumpAndSettle();
    expect(find.text('Your edits to a.txt are not saved.'), findsOneWidget);
  });

  test('a session closed while reading or saving ends quietly', () async {
    final h = _FilesHost()..readGate = Completer<void>();
    final reading = FileEditSession(
      client: h,
      path: '/proj/a.txt',
      displayPath: 'a.txt',
    );
    final load = reading.load();
    reading.dispose();
    h.readGate!.complete();
    await load;

    h.readGate = null;
    final saving = FileEditSession(
      client: h,
      path: '/proj/a.txt',
      displayPath: 'a.txt',
    );
    await saving.load();
    saving.controller.text = 'new\n';
    final save = saving.save();
    saving.dispose();
    expect(await save, FileSaveResult.saved);
    expect(h.files['/proj/a.txt'], 'new\n');
  });

  testWidgets('Edit, then Save appears once the text changes, and saves', (
    tester,
  ) async {
    await pumpPanel(tester);
    await tester.tap(find.text('a.txt'));
    await tester.pumpAndSettle();
    expect(find.text('Save'), findsNothing);

    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);
    expect(find.text('Save'), findsNothing);

    await tester.enterText(field, 'alpha two\n');
    await tester.pump();
    expect(find.text('● Unsaved'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(host.files['/proj/a.txt'], 'alpha two\n');
    expect(find.text('Save'), findsNothing);
    expect(find.text('● Unsaved'), findsNothing);
    // Still editing; Stop Editing goes back to the source view.
    expect(find.text('Done'), findsNothing);
    await tester.tap(find.byTooltip('Stop Editing'));
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(find.textContaining('alpha two'), findsOneWidget);
  });

  testWidgets('Cmd+S saves', (tester) async {
    await pumpPanel(tester);
    await tester.tap(find.text('a.txt'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(field, 'saved by keys\n');
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(host.files['/proj/a.txt'], 'saved by keys\n');
  });

  testWidgets('unsaved edits survive leaving the panel', (tester) async {
    await pumpPanel(tester);
    await tester.tap(find.text('a.txt'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(field, 'half done\n');
    await tester.pump();

    await pumpPanel(tester, showFiles: false);
    await pumpPanel(tester);
    expect(find.text('● Unsaved'), findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, 'half done\n');
    expect(host.writes, isEmpty);
  });

  testWidgets('opening another file asks before dropping edits', (
    tester,
  ) async {
    await pumpPanel(tester);
    await tester.tap(find.text('a.txt'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(field, 'changed\n');
    await tester.pump();

    await tester.tap(find.text('b.txt'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, 'changed\n');

    await tester.tap(find.text('b.txt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(find.textContaining('bravo'), findsOneWidget);
    expect(host.files['/proj/a.txt'], 'alpha\n');
  });

  testWidgets('a file an agent changed meanwhile is not overwritten silently', (
    tester,
  ) async {
    await pumpPanel(tester);
    await tester.tap(find.text('a.txt'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(field, 'mine\n');
    await tester.pump();
    host.changeOnDisk('/proj/a.txt', 'agent\n');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('File changed on disk'), findsOneWidget);
    await tester.tap(find.text('Discard mine & reload'));
    await tester.pumpAndSettle();
    expect(host.files['/proj/a.txt'], 'agent\n');
    expect(tester.widget<TextField>(field).controller!.text, 'agent\n');
  });

  testWidgets('without the Host there is no Edit button', (tester) async {
    host.connected = false;
    await pumpPanel(tester);
    expect(find.byTooltip('Edit'), findsNothing);
  });
}
