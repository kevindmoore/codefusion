import 'dart:io';

import 'package:codefusion/features/files/file_explorer_panel.dart';
import 'package:codefusion/features/files/markdown_file_view.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

void main() {
  final sep = Platform.pathSeparator;

  test('recognises Markdown files', () {
    expect(MarkdownFileView.isMarkdownPath('/a/README.md'), isTrue);
    expect(MarkdownFileView.isMarkdownPath('/a/notes.MARKDOWN'), isTrue);
    expect(MarkdownFileView.isMarkdownPath('/a/main.dart'), isFalse);
    expect(
      MarkdownFileView.isMarkdownPath(
        '/a.md$sep'
        'Makefile',
      ),
      isFalse,
    );
  });

  test('resolves relative links and skips web links and anchors', () {
    final from = ['', 'p', 'doc', 'guide.md'].join(sep);
    expect(
      MarkdownFileView.resolveRelativeLink(from, '../README.md'),
      ['', 'p', 'README.md'].join(sep),
    );
    expect(
      MarkdownFileView.resolveRelativeLink(from, './setup%20notes.md#top'),
      ['', 'p', 'doc', 'setup notes.md'].join(sep),
    );
    expect(MarkdownFileView.resolveRelativeLink(from, 'https://x.dev'), null);
    expect(MarkdownFileView.resolveRelativeLink(from, '#install'), null);
  });

  testWidgets('a Markdown file shows rendered, with its source a tap away', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('cf_md_');
    addTearDown(() => dir.deleteSync(recursive: true));
    Directory('${dir.path}${sep}doc').createSync();
    File('${dir.path}${sep}doc${sep}other.md')
        .writeAsStringSync('# Other page\n');
    File('${dir.path}${sep}README.md').writeAsStringSync(
      '# Project Title\n\n'
      '| Name | Value |\n|------|-------|\n| alpha | 1 |\n\n'
      'See [the other page](doc/other.md).\n',
    );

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
    await tester.tap(find.text('README.md'));
    await tester.pumpAndSettle();

    expect(find.byType(Markdown), findsOneWidget);
    expect(find.text('Project Title'), findsOneWidget);
    expect(find.text('alpha'), findsOneWidget);
    expect(find.byType(Table), findsOneWidget);

    await tester.tap(find.byTooltip('Show Source'));
    await tester.pumpAndSettle();
    expect(find.byType(Markdown), findsNothing);
    expect(
      find.textContaining('# Project Title', findRichText: true),
      findsWidgets,
    );

    await tester.tap(find.byTooltip('Show Preview'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('the other page', findRichText: true));
    await tester.pumpAndSettle();
    expect(find.text('Other page'), findsOneWidget);
    expect(store.filesViewFor(dir.path).openFile, endsWith('other.md'));
  });
}
