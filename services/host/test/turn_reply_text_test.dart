import 'package:codefusion_host/src/turn_reply_text.dart';
import 'package:test/test.dart';

void main() {
  test('text before and after a tool call is two paragraphs', () {
    final r = TurnReplyText(wholeMessages: false);
    expect(r.add("I'll check"), '');
    expect(r.add(' the file.'), '', reason: 'still the same sentence');
    r
      ..toolCalled()
      ..toolCalled();
    // The app shows the tool call between them, so it needs no break.
    expect(r.add('Found'), '');
    expect(r.add(' it.'), '');
    expect(r.text, "I'll check the file.\n\nFound it.");
  });

  test('finished messages in a row are paragraphs, for the app too', () {
    final r = TurnReplyText(wholeMessages: true);
    expect(r.add('One.'), '');
    expect(r.add('Two.'), '\n\n');
    expect(r.text, 'One.\n\nTwo.');
  });

  test('a break already there is not doubled, nor added at the start', () {
    final r = TurnReplyText(wholeMessages: true)..toolCalled();
    r
      ..add('One.\n')
      ..add('Two.')
      ..add('\n\nThree.')
      ..add('');
    expect(r.text, 'One.\nTwo.\n\nThree.');
  });
}
