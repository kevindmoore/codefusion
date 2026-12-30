import 'package:codefusion/features/conversation/message_bubble.dart';
import 'package:codefusion/features/files/file_explorer_panel.dart';
import 'package:codefusion/features/files/open_in_files.dart';
import 'package:codefusion/features/files/source_text_view.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

/// `/proj` with 80 files at the top, two `a.dart` and one long `deep.dart`.
class _Host extends FakeHostClient {
  static const _tree = {
    '/proj': ['/proj/zlib/'],
    '/proj/zlib': ['/proj/zlib/one/', '/proj/zlib/two/'],
    '/proj/zlib/one': ['/proj/zlib/one/a.dart'],
    '/proj/zlib/two': ['/proj/zlib/two/a.dart', '/proj/zlib/two/deep.dart'],
  };
  Object? findError;

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async {
    switch (method) {
      case HostMethods.fsFind:
        if (findError case final e?) throw e;
        final name = payload['name'];
        return {
          'paths': [
            for (final files in _tree.values)
              for (final f in files)
                if (f.endsWith('/$name')) f,
          ],
        };
      case HostMethods.fsList:
        final dir = payload['dirPath']! as String;
        return {
          'entries': [
            if (dir == '/proj')
              for (var i = 10; i < 90; i++)
                {'path': '/proj/f$i.txt', 'name': 'f$i.txt', 'isDir': false},
            for (final f in _tree[dir]!)
              if (f.endsWith('/'))
                {
                  'path': f.substring(0, f.length - 1),
                  'name': f.split('/').reversed.elementAt(1),
                  'isDir': true,
                }
              else
                {'path': f, 'name': f.split('/').last, 'isDir': false},
          ],
        };
      case HostMethods.fsRead:
        return {
          'lines': [
            for (var i = 1; i <= 400; i++) '// ${payload['filePath']} $i',
          ],
        };
    }
    return super.request(method, payload);
  }
}

void main() {
  late _Host host;
  late WorkspaceStore store;
  late List<String> copied;

  setUp(() {
    copied = [];
    host = _Host();
    store = WorkspaceStore(host);
    store.projects.value = [
      Project(
        id: 'p1',
        name: 'Demo',
        rootPath: '/proj',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    ];
    store.selectedProjectId.value = 'p1';
  });

  /// A chat message, which gives way to the Files panel as a tab would.
  Future<void> pumpChat(WidgetTester tester, String text) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    tester.view.physicalSize = const Size(1200, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var files = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => files
                ? FileExplorerPanel(store: store)
                : MessageBubble(
                    entry: ChatEntry(id: 'a', role: 'assistant', text: text),
                    onOpenFileLink: (path, line) => openInFiles(
                      context,
                      store,
                      path,
                      line: line,
                      showFiles: () => setState(() => files = true),
                    ),
                  ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a blue file name opens in Files, at its line', (tester) async {
    await pumpChat(tester, 'Fixed `two/deep.dart:300-310` today.');
    await tester.tapOnText(find.textRange.ofSubstring('deep.dart').first);
    await tester.pumpAndSettle();

    final view = tester.widget<SourceTextView>(find.byType(SourceTextView));
    expect(view.filePath, '/proj/zlib/two/deep.dart');
    expect(view.line, 300);
    expect(copied, isEmpty);
    // The marked line is on screen, and the tree is unfolded and scrolled
    // down to the file.
    final mark = tester.getRect(find.byKey(const ValueKey('linked-line')));
    expect(mark.top, inInclusiveRange(40, 660));
    final row = tester.getRect(find.text('deep.dart'));
    expect(row.top, inInclusiveRange(0, 690));
    expect(store.fileToShow.value, isNull);
  });

  testWidgets('a link followed while Files is open replaces the file', (
    tester,
  ) async {
    await pumpChat(tester, '`deep.dart`');
    await tester.tapOnText(find.textRange.ofSubstring('deep.dart').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('linked-line')), findsNothing);

    store.fileToShow.value = (path: '/proj/zlib/one/a.dart', line: 5);
    await tester.pumpAndSettle();
    final view = tester.widget<SourceTextView>(find.byType(SourceTextView));
    expect((view.filePath, view.line), ('/proj/zlib/one/a.dart', 5));
  });

  testWidgets('asks which one when several files have the name', (
    tester,
  ) async {
    await pumpChat(tester, 'See `a.dart`.');
    await tester.tapOnText(find.textRange.ofSubstring('a.dart'));
    await tester.pumpAndSettle();
    expect(find.text('Which file?'), findsOneWidget);
    await tester.tap(find.text('zlib/two/a.dart'));
    await tester.pumpAndSettle();
    final view = tester.widget<SourceTextView>(find.byType(SourceTextView));
    expect(view.filePath, '/proj/zlib/two/a.dart');
  });

  testWidgets('says so when there is no such file or the Host is older', (
    tester,
  ) async {
    await pumpChat(tester, 'See `gone.dart`.');
    await tester.tapOnText(find.textRange.ofSubstring('gone.dart').first);
    await tester.pumpAndSettle();
    expect(
      find.text('gone.dart was not found in this project.'),
      findsOneWidget,
    );
    host.findError = StateError('Unsupported operation: Unknown method: x');
    await tester.tapOnText(find.textRange.ofSubstring('gone.dart').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Restart the Host'), findsOneWidget);
    expect(find.byType(FileExplorerPanel), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a command still copies', (tester) async {
    await pumpChat(tester, 'Run `flutter test` now.');
    await tester.tapOnText(find.textRange.ofSubstring('flutter'));
    await tester.pump();
    expect(copied, ['flutter test']);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
  });
}
