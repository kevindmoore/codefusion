import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/git/diff_file_strip.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const files = [
    GitChangedFile(path: 'lib/a.dart', status: 'M', additions: 5, deletions: 2),
    GitChangedFile(
      path: 'lib/b.dart',
      status: 'A',
      additions: 20,
      deletions: 0,
    ),
    GitChangedFile(path: 'lib/c.dart', status: 'M', additions: 1, deletions: 1),
  ];

  testWidgets('DiffFileStrip shows all changed files and steps Prev/Next', (
    tester,
  ) async {
    String selected = 'lib/a.dart';

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => DiffFileStrip(
              files: files,
              selectedPath: selected,
              onSelectFile: (path) => setState(() => selected = path),
            ),
          ),
        ),
      ),
    );

    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.text('a.dart'), findsOneWidget);
    expect(find.text('b.dart'), findsOneWidget);
    expect(find.text('c.dart'), findsOneWidget);

    await tester.tap(find.byTooltip('Next Changed File'));
    await tester.pumpAndSettle();
    expect(selected, 'lib/b.dart');
    expect(find.text('2 / 3'), findsOneWidget);

    await tester.tap(find.text('2 / 3'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('lib/c.dart'));
    await tester.pumpAndSettle();
    expect(selected, 'lib/c.dart');
    expect(find.text('3 / 3'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous Changed File'));
    await tester.pumpAndSettle();
    expect(selected, 'lib/b.dart');
  });
}
