import 'package:codefusion/features/conversation/message_bubble.dart';
import 'package:codefusion/features/conversation/sentence_gaps.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('glued sentences get their break back', () {
    const cases = {
      "I'll check the file.Found it here.":
          "I'll check the file.\n\nFound it here.",
      'Now the tests:All 330 pass.': 'Now the tests:\n\nAll 330 pass.',
      'It works.I ran it.': 'It works.\n\nI ran it.',
      'Edited `a.dart`.`flutter analyze` is clean.':
          'Edited `a.dart`.\n\n`flutter analyze` is clean.',
      'Drive it in Chrome.Both build.': 'Drive it in Chrome.\n\nBoth build.',
      '**It is fixed.**Hot restart it.': '**It is fixed.**\n\nHot restart it.',
      'It is fixed.**Next step:** test.':
          'It is fixed.\n\n**Next step:** test.',
    };
    cases.forEach((glued, fixed) => expect(restoreSentenceGaps(glued), fixed));
  });

  test('names, code, links and good text are left alone', () {
    for (final text in [
      'One sentence. Another one.\n\nA paragraph.',
      'Use System.Text for this, or Icons.Check there.',
      'Call `foo.The bar` now.',
      '```dart\nfinal a = b.The c;\n```',
      '```dart\nstill streaming.The code',
      'See https://example.com/a.The page or lib/a.The file.',
      'Version 0.1.1 at 10:30, e.g. this.',
      '- **Now:** in the App Store',
    ]) {
      expect(restoreSentenceGaps(text), text);
    }
  });

  testWidgets('a saved reply shows as paragraphs; what you typed is as is', (
    tester,
  ) async {
    Future<void> pump(String role) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MessageBubble(
            entry: ChatEntry(
              id: role,
              role: role,
              text: 'Checking the file.Found it here.',
            ),
          ),
        ),
      ),
    );
    await pump('assistant');
    expect(find.text('Found it here.', findRichText: true), findsOneWidget);
    await pump('user');
    expect(
      find.text('Checking the file.Found it here.', findRichText: true),
      findsOneWidget,
    );
  });
}
