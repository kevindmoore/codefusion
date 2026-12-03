import 'package:codefusion/features/git/changed_files_panel.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'ChangedFilesPanel preserves collapsed directories across file selection and remounts',
    (tester) async {
      final store = WorkspaceStore(
        HostClient(Uri.parse('ws://127.0.0.1:1/ws')),
      );
      store.changedFiles.value = const [
        GitChangedFile(
          path: 'lib/alpha/a.dart',
          status: 'M',
          additions: 2,
          deletions: 1,
        ),
        GitChangedFile(
          path: 'lib/beta/b.dart',
          status: 'M',
          additions: 3,
          deletions: 0,
        ),
      ];

      var panelKey = const ValueKey('changes-1');
      var selectedCallbacks = 0;

      Future<void> pumpPanel() async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ChangedFilesPanel(
                key: panelKey,
                store: store,
                onFileSelected: () => selectedCallbacks++,
              ),
            ),
          ),
        );
      }

      await pumpPanel();
      expect(find.text('a.dart'), findsOneWidget);
      expect(find.text('b.dart'), findsOneWidget);

      // Collapse `alpha` directory.
      await tester.tap(find.text('alpha'));
      await tester.pump();
      expect(find.text('a.dart'), findsNothing);
      expect(find.text('b.dart'), findsOneWidget);

      // Click `b.dart` and simulate workspace remounting ChangedFilesPanel.
      await tester.tap(find.text('b.dart'));
      await tester.pump();
      expect(selectedCallbacks, 1);

      panelKey = const ValueKey('changes-2');
      await pumpPanel();

      // `alpha` must remain collapsed after remount.
      expect(find.text('a.dart'), findsNothing);
      expect(find.text('b.dart'), findsOneWidget);

      // Expand All restores `a.dart`.
      await tester.tap(find.byTooltip('Expand All'));
      await tester.pump();
      expect(find.text('a.dart'), findsOneWidget);
    },
  );
}
