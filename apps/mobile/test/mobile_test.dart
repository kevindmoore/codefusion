import 'package:codefusion_mobile/main.dart';
import 'package:codefusion_mobile/mobile_store.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'CodeFusion Mobile navigates Projects, Chat permissions, inline Changes, and Runners',
    (tester) async {
      final store = MobileRemoteStore();
      final now = DateTime.now().toUtc();
      store.projects.value = [
        Project(
          id: 'p1',
          name: 'CodeFusion',
          rootPath: '/tmp/codefusion',
          createdAt: now,
          updatedAt: now,
        ),
      ];
      store.pendingPermission.value = (
        id: 'perm-1',
        tool: 'Bash',
        desc: 'Run dart test',
      );
      store.changedFiles.value = const [
        GitChangedFile(
          path: 'lib/app.dart',
          status: 'M',
          additions: 1,
          deletions: 0,
        ),
      ];
      store.hunksByFile.value = const {
        'lib/app.dart': [
          DiffHunk(
            header: '@@ -1,1 +1,2 @@',
            oldStart: 1,
            oldCount: 1,
            newStart: 1,
            newCount: 2,
            lines: [
              DiffLine(
                kind: DiffLineKind.add,
                content: 'final ok = true;',
                newLineNumber: 2,
              ),
            ],
          ),
        ],
      };
      store.runners.value = const [
        RunnerConfig(
          id: 'r1',
          projectId: 'p1',
          name: 'Flutter App',
          executable: 'flutter',
          arguments: ['run'],
        ),
      ];

      await tester.pumpWidget(CodeFusionMobileApp(store: store));
      await tester.pumpAndSettle();
      expect(find.text('CodeFusion'), findsOneWidget);

      await tester.tap(find.text('Chat'));
      await tester.pumpAndSettle();
      expect(find.text('Approve Bash: Run dart test'), findsOneWidget);
      await tester.tap(find.text('Allow'));
      await tester.pumpAndSettle();
      expect(find.text('Approve Bash: Run dart test'), findsNothing);

      await tester.tap(find.text('Changes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('lib/app.dart'));
      await tester.pumpAndSettle();
      expect(find.text('2 final ok = true;'), findsOneWidget);

      await tester.tap(find.text('Runners'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(find.text('Stop'), findsOneWidget);
    },
  );
}
