import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/conversation/turn_review_summary_bar.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('TurnReviewSummaryBar displays totals and triggers onReview', (
    tester,
  ) async {
    var reviewed = false;
    final files = [
      const GitChangedFile(
        path: 'lib/a.dart',
        status: 'M',
        additions: 12,
        deletions: 1,
      ),
      const GitChangedFile(
        path: 'lib/b.dart',
        status: 'A',
        additions: 393,
        deletions: 0,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: TurnReviewSummaryBar(
            files: files,
            onReview: () => reviewed = true,
          ),
        ),
      ),
    );

    expect(find.text('2 files changed'), findsOneWidget);
    expect(find.text('+405'), findsOneWidget);
    expect(find.text('-1'), findsOneWidget);
    expect(find.text('Review'), findsOneWidget);

    await tester.tap(find.text('Review'));
    await tester.pump();
    expect(reviewed, isTrue);
  });
}
