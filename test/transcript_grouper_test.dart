import 'package:codefusion/features/conversation/chat_display_items.dart';
import 'package:codefusion/features/conversation/transcript_grouper.dart';
import 'package:codefusion/features/home/state/chat_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const tools = [
    ChatEntry(id: 't1', role: 'tool', text: 'Used tool: Bash'),
    ChatEntry(id: 't2', role: 'tool', text: 'Used tool: Edit'),
  ];

  test('a growing reply reuses the grouping before it', () {
    final grouper = TranscriptGrouper();
    final first = grouper.group([
      ...tools,
      const ChatEntry(id: 'a', role: 'assistant', text: 'Hel'),
    ], working: true);

    final next = grouper.group([
      ...tools,
      const ChatEntry(id: 'a', role: 'assistant', text: 'Hello'),
    ], working: true);

    expect(identical(first.first, next.first), isTrue);
    expect((next.last as MessageItem).entry.text, 'Hello');
  });

  test('matches a full regroup', () {
    final grouper = TranscriptGrouper();
    final entries = [
      ...tools,
      const ChatEntry(id: 'a', role: 'assistant', text: 'Hel'),
    ];
    grouper.group(entries, working: true);
    final grown = [
      ...entries.take(2),
      const ChatEntry(id: 'a', role: 'assistant', text: 'Hello'),
    ];
    final cached = grouper.group(grown, working: true);
    final fresh = ChatDisplayItem.group(
      grown,
      collapseFinished: true,
      working: true,
    );
    expect(cached.length, fresh.length);
    expect(cached.first, isA<ToolRunItem>());
    expect(
      (cached.first as ToolRunItem).label,
      (fresh.first as ToolRunItem).label,
    );
  });

  test('a new tool call regroups', () {
    final grouper = TranscriptGrouper();
    grouper.group(tools.take(1).toList(), working: true);
    final items = grouper.group(tools, working: true);
    expect(items.single, isA<ToolRunItem>());
  });
}
