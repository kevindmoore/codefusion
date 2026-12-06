import 'package:codefusion/features/conversation/chat_display_items.dart';
import 'package:codefusion/features/home/state/chat_entry.dart';

/// Groups a transcript for display, remembering the last result.
///
/// While a reply streams, every token replaces only the last entry; the
/// grouping before it can't change, so it is reused instead of regrouping
/// (and re-parsing every tool call of) a long chat on each token.
class TranscriptGrouper {
  List<ChatEntry>? _entries;
  bool? _working;
  List<ChatDisplayItem> _items = const [];

  List<ChatDisplayItem> group(
    List<ChatEntry> entries, {
    required bool working,
  }) {
    final previous = _entries;
    if (previous != null && _working == working) {
      if (identical(previous, entries)) return _items;
      if (_onlyLastTextChanged(previous, entries)) {
        _items = [..._items.take(_items.length - 1), MessageItem(entries.last)];
        _entries = entries;
        return _items;
      }
    }
    _items = ChatDisplayItem.group(
      entries,
      collapseFinished: true,
      working: working,
    );
    _entries = entries;
    _working = working;
    return _items;
  }

  /// Same entries but the last, and neither last one is a tool call (only
  /// tool calls fold together, so a last message is always its own item).
  static bool _onlyLastTextChanged(List<ChatEntry> a, List<ChatEntry> b) {
    if (a.isEmpty || a.length != b.length) return false;
    if (a.last.role == 'tool' || b.last.role == 'tool') return false;
    for (var i = 0; i < b.length - 1; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }
}
