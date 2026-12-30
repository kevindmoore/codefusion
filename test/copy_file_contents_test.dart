import 'package:codefusion/features/files/file_editor_dialog.dart';
import 'package:codefusion/features/files/file_explorer_panel.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

const _readme = '# Title\n\n- **one**\n- two';

class _Host extends FakeHostClient {
  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async => switch (method) {
    HostMethods.fsList => {
      'entries': [
        for (final n in ['README.md', 'gone.txt'])
          {'path': '/proj/$n', 'name': n, 'isDir': false},
      ],
    },
    HostMethods.fsRead when payload['filePath'] == '/proj/gone.txt' =>
      throw StateError('no such file'),
    HostMethods.fsRead => {'lines': _readme.split('\n')},
    HostMethods.fsReadText => {
      'content': _readme,
      'modifiedMs': 1,
      'crlf': false,
    },
    _ => await super.request(method, payload),
  };
}

void main() {
  late WorkspaceStore store;
  String? copied;
  final copy = find.byTooltip('Copy Contents');

  setUp(() {
    copied = null;
    store = WorkspaceStore(_Host());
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

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'the Files panel copies the whole file, or what is being edited',
    (tester) async {
      await pump(tester, FileExplorerPanel(store: store));
      expect(copy, findsNothing);
      await tester.tap(find.text('README.md'));
      await tester.pumpAndSettle();

      // Shown as a preview, copied as Markdown.
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(copied, _readme);
      await tester.pump(const Duration(seconds: 2));

      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('file-editor-field')),
        'unsaved',
      );
      await tester.pump();
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(copied, 'unsaved');
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets('a file that cannot be read has nothing to copy', (tester) async {
    await pump(tester, FileExplorerPanel(store: store));
    await tester.tap(find.text('gone.txt'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Cannot read file'), findsOneWidget);
    expect(copy, findsNothing);
  });

  testWidgets('the file window copies the whole file', (tester) async {
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showFileEditor(context, store, '/proj/README.md'),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(copied, _readme);
    await tester.pump(const Duration(seconds: 2));
  });
}
