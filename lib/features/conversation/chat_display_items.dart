import 'package:codefusion/features/conversation/permission_summary.dart';
import 'package:codefusion/features/home/state/chat_entry.dart';

/// What the transcript draws: one message, or a run of file reads folded
/// into a single expandable line.
sealed class ChatDisplayItem {
  const ChatDisplayItem();

  /// Folds each run of two or more consecutive Read tool calls into one
  /// [ReadGroupItem]. Everything else, including a lone read, stays a
  /// [MessageItem]. The saved history is untouched.
  ///
  /// With [collapseFinished], every run of two or more tool calls is folded
  /// into one [ToolRunItem] instead, including the run the agent is still
  /// adding to (flagged `live`, so the header counts up and shows the call in
  /// progress). A run is done once anything follows it (the agent wrote text,
  /// the user sent a message), or when the turn is no longer [working].
  static List<ChatDisplayItem> group(
    List<ChatEntry> entries, {
    bool collapseFinished = false,
    bool working = false,
  }) {
    if (!collapseFinished) return _groupReads(entries);
    final items = <ChatDisplayItem>[];
    var i = 0;
    while (i < entries.length) {
      if (entries[i].role != 'tool') {
        items.add(MessageItem(entries[i++]));
        continue;
      }
      var end = i;
      while (end < entries.length && entries[end].role == 'tool') {
        end++;
      }
      final run = entries.sublist(i, end);
      final live = working && end == entries.length;
      final reads = _groupReads(run);
      // A live run of nothing but reads keeps its "Read N files" header,
      // which names the files; any other live run, and every finished one,
      // folds into the counting header.
      final onlyReads =
          live && reads.length == 1 && reads.single is ReadGroupItem;
      if (run.length > 1 && !onlyReads) {
        items.add(ToolRunItem(id: run.first.id, entries: run, live: live));
      } else {
        items.addAll(reads);
      }
      i = end;
    }
    return items;
  }

  static List<ChatDisplayItem> _groupReads(List<ChatEntry> entries) {
    final items = <ChatDisplayItem>[];
    final run = <({ChatEntry entry, String path})>[];

    void flush() {
      if (run.length == 1) {
        items.add(MessageItem(run.single.entry));
      } else if (run.length > 1) {
        items.add(
          ReadGroupItem(
            id: run.first.entry.id,
            paths: [for (final r in run) r.path],
            entries: [for (final r in run) r.entry],
          ),
        );
      }
      run.clear();
    }

    for (final entry in entries) {
      // Only Read/View rows are worth parsing; this runs on every rebuild
      // while a reply streams, so skip the JSON decode for all other tools.
      final lowerName = entry.text.toLowerCase();
      final path =
          entry.role == 'tool' &&
              (lowerName.contains('read') || lowerName.contains('view'))
          ? PermissionSummary.summarizeTool(
              entry.text,
              entry.toolDetails,
            ).readPath
          : null;
      if (path != null) {
        run.add((entry: entry, path: path));
      } else {
        flush();
        items.add(MessageItem(entry));
      }
    }
    flush();
    return items;
  }
}

/// A stretch of tool calls (edits, reads, commands) folded into one line such
/// as "Used 7 tools: 3 edited, 2 read, 2 other", or "Using 7 tools: ..." while
/// the agent is still adding to it.
class ToolRunItem extends ChatDisplayItem {
  const ToolRunItem({
    required this.id,
    required this.entries,
    this.live = false,
  });

  /// The first call's id; stable while the run grows.
  final String id;
  final List<ChatEntry> entries;

  /// The agent is still adding calls to this run.
  final bool live;

  /// What the newest call is doing, e.g. "Edited b.dart".
  String get latestTitle {
    final last = entries.last;
    return PermissionSummary.summarizeTool(last.text, last.toolDetails).title;
  }

  /// How many calls edited or wrote a file, read one, or did anything else.
  ({int edited, int read, int other}) get counts {
    var edited = 0;
    var read = 0;
    var other = 0;
    for (final e in entries) {
      final title = PermissionSummary.summarizeTool(
        e.text,
        e.toolDetails,
      ).title;
      if (title.startsWith('Edited ') || title.startsWith('Wrote ')) {
        edited++;
      } else if (title.startsWith('Read ')) {
        read++;
      } else {
        other++;
      }
    }
    return (edited: edited, read: read, other: other);
  }

  /// "Used 7 tools: 3 edited, 2 read, 2 other" ("Using ..." while live).
  String get label {
    final c = counts;
    final parts = [
      if (c.edited > 0) '${c.edited} edited',
      if (c.read > 0) '${c.read} read',
      if (c.other > 0) '${c.other} other',
    ];
    final verb = live ? 'Using' : 'Used';
    return '$verb ${entries.length} tools: ${parts.join(', ')}';
  }
}

class MessageItem extends ChatDisplayItem {
  const MessageItem(this.entry);

  final ChatEntry entry;
}

class ReadGroupItem extends ChatDisplayItem {
  const ReadGroupItem({
    required this.id,
    required this.paths,
    required this.entries,
  });

  /// The first read's id; stable while later reads join the group.
  final String id;

  /// Every read in order; a file read in chunks appears once per chunk.
  final List<String> paths;
  final List<ChatEntry> entries;

  /// Each file once, in the order it was first read.
  List<String> get uniquePaths => paths.toSet().toList();
}
