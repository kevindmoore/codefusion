import 'package:flutter_test/flutter_test.dart';

import 'package:codefusion/features/conversation/paragraph_breaker.dart';

void main() {
  const wall =
      'I checked the Host log and found the cause of the problem. '
      'The turn ran for almost an hour while other chats edited the folder. '
      'That made the time window pick up every change in the project. '
      'I now track overlapping turns per folder and keep only named edits. '
      'The old saved lists stay wrong until each chat runs again.';

  test('short text is left alone', () {
    expect(breakLongParagraph('One. Two. Three.'), 'One. Two. Three.');
  });

  test('a wall of sentences becomes several paragraphs', () {
    final out = breakLongParagraph(wall);
    final parts = out.split('\n\n');
    expect(parts.length, greaterThan(1));
    // Nothing is lost or reordered.
    expect(out.replaceAll('\n\n', ' '), wall);
  });

  test('never splits inside inline code or bold', () {
    final text =
        'Open `a. B` first and then read the notes very carefully today. '
        'Then run the **big. Scary** step in the app and wait a little. '
        'After that check the output for anything that looks wrong here. '
        'Finally close the window and tell me what you saw on the screen.';
    for (final part in breakLongParagraph(text).split('\n\n')) {
      expect('`'.allMatches(part).length.isEven, isTrue, reason: part);
      expect('**'.allMatches(part).length.isEven, isTrue, reason: part);
    }
  });

  test('abbreviations and paths do not trigger a break', () {
    final text =
        'Edit lib/main.dart and the e.g. helper in lib/util.dart before you '
        'run the checks again, since version 1.2 changed the defaults a lot '
        'and the old values no longer apply to any of the screens we have.';
    expect(breakLongParagraph(text), text);
  });
}
