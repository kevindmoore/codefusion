import 'package:codefusion/features/git/changed_files_panel.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

GitChangedFile _f(String path) =>
    GitChangedFile(path: path, status: 'M', additions: 1, deletions: 1);

void main() {
  testWidgets('a long change list starting with android/ reaches lib/ files', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    store.changedFiles.value = [
      for (var i = 0; i < 36; i++)
        _f('android/app/src/main/res/mipmap-$i/ic_launcher.png'),
      for (var i = 0; i < 30; i++) _f('ios/Runner/Icon-$i.png'),
      for (var i = 0; i < 20; i++) _f('lib/features/x/file_$i.dart'),
      _f('pubspec.yaml'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChangedFilesPanel(store: store, onFileSelected: () {}),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Changes (87)'), findsOneWidget);
    // Single-child folder chain is folded into one row.
    expect(find.text('android/app/src/main/res'), findsOneWidget);
    expect(find.text('app'), findsNothing);
    // The list shows its scrollbar without hovering, so more rows are visible.
    expect(
      find.byWidgetPredicate(
        (w) => w is Scrollbar && w.thumbVisibility == true,
      ),
      findsOneWidget,
    );

    final list = find
        .descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('pubspec.yaml'),
      300,
      scrollable: list,
      maxScrolls: 200,
    );
    expect(find.text('pubspec.yaml'), findsOneWidget);
  });
}
