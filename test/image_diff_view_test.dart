import 'dart:convert';

import 'package:codefusion/features/git/graphical_diff_viewer.dart';
import 'package:codefusion/features/git/image_diff_view.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

/// A 1x1 transparent PNG.
final _pngBase64 = base64Encode(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAC'
    'hwGA60e6kgAAAABJRU5ErkJggg==',
  ),
);

WorkspaceStore _store(FakeHostClient client, String path) {
  final store = WorkspaceStore(client);
  store.activeBaseline.value = GitBaseline(
    assignmentId: 'a',
    repositoryDir: '/repo',
    executionDir: '/repo',
    branch: 'main',
    baseSha: '0123456789abcdef0123456789abcdef01234567',
    capturedAt: DateTime.utc(2026),
  );
  store.selectedChangedFilePath.value = path;
  return store;
}

Future<void> _pump(WidgetTester tester, WorkspaceStore store) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: GraphicalDiffViewer(store: store)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('image paths are recognised by extension', () {
    expect(ImageDiffView.isImagePath('assets/logo.PNG'), isTrue);
    expect(ImageDiffView.isImagePath('a/b/photo.jpeg'), isTrue);
    expect(ImageDiffView.isImagePath('lib/main.dart'), isFalse);
    expect(ImageDiffView.isImagePath('Makefile'), isFalse);
  });

  testWidgets('a changed PNG shows its before and after pictures', (
    tester,
  ) async {
    final client = FakeHostClient()
      ..fileImages = {'before': _pngBase64, 'after': _pngBase64};
    final store = _store(client, 'assets/logo.png');
    addTearDown(store.dispose);
    await _pump(tester, store);

    expect(find.textContaining('Before ·'), findsOneWidget);
    expect(find.textContaining('After ·'), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(2));
    expect(find.text('No diff hunks available for this file.'), findsNothing);
  });

  testWidgets('a new PNG is shown once, labelled Added', (tester) async {
    final client = FakeHostClient()..fileImages = {'after': _pngBase64};
    final store = _store(client, 'assets/new.png');
    addTearDown(store.dispose);
    await _pump(tester, store);

    expect(find.textContaining('Added ·'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('an image too large to send says so', (tester) async {
    final client = FakeHostClient()..fileImages = {'tooLarge': true};
    final store = _store(client, 'assets/huge.png');
    addTearDown(store.dispose);
    await _pump(tester, store);

    expect(find.text('This image is too large to show here.'), findsOneWidget);
  });

  testWidgets('text files still show the text diff', (tester) async {
    final store = _store(FakeHostClient(), 'lib/main.dart');
    addTearDown(store.dispose);
    await _pump(tester, store);

    expect(find.byType(ImageDiffView), findsNothing);
    expect(find.text('No diff hunks available for this file.'), findsOneWidget);
  });
}
