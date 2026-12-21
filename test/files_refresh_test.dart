import 'dart:async';
import 'dart:io';

import 'package:codefusion/features/files/file_explorer_panel.dart';
import 'package:codefusion/features/home/state/project_dir_watcher.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

void main() {
  final sep = Platform.pathSeparator;

  testWidgets('a file added to an open folder shows without a manual refresh', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('cf_files_refresh_');
    addTearDown(() => dir.deleteSync(recursive: true));
    Directory('${dir.path}${sep}build').createSync();
    File('${dir.path}${sep}build${sep}old.txt').writeAsStringSync('x');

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
    await tester.tap(find.text('build'));
    await tester.pumpAndSettle();
    expect(find.text('old.txt'), findsOneWidget);

    // An agent writes a new file; the watcher (or a finished turn) says so.
    File('${dir.path}${sep}build${sep}handoff-prompt.md')
        .writeAsStringSync('# Handoff\n');
    store.fileTreeRevision.value++;
    await tester.pumpAndSettle();

    expect(find.text('handoff-prompt.md'), findsOneWidget);
  });

  test(
    'the watcher reports changes inside build/ to the Files panel',
    () async {
      final dir = Directory.systemTemp.createTempSync('cf_watch_build_');
      addTearDown(() => dir.deleteSync(recursive: true));
      Directory('${dir.path}${sep}build').createSync();
      // macOS replays the creation of folders made just now; let that pass,
      // as it has for a real project.
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      final tree = Completer<void>();
      var changeListCalls = 0;
      final watcher = ProjectDirWatcher(
        onChange: ({required gitChanged}) => changeListCalls++,
        onTreeChange: () {
          if (!tree.isCompleted) tree.complete();
        },
      );
      addTearDown(watcher.stop);
      watcher.watch(dir.path);

      // Linux adds its watch on each subfolder some time after watch()
      // returns, so keep writing until the change is seen. Each wait is
      // longer than the watcher's 450 ms debounce, which a write restarts.
      final file = File('${dir.path}${sep}build${sep}handoff-prompt.md');
      for (var i = 0; !tree.isCompleted; i++) {
        if (i == 15) fail('no tree change reported within 15 seconds');
        file.writeAsStringSync('x$i');
        await Future.any([
          tree.future,
          Future<void>.delayed(const Duration(seconds: 1)),
        ]);
      }
      // Build output still doesn't trigger a change-list refresh.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(changeListCalls, 0);
    },
  );
}
