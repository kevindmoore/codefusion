import 'package:core/core.dart';

/// Parses unified diff output (`git diff -U3`) into [DiffHunk] models.
List<DiffHunk> parseUnifiedDiff(String rawDiff) {
  final hunks = <DiffHunk>[];
  final headerRegex = RegExp(
    r'^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@(.*)$',
  );
  DiffHunk? current;
  var lines = <DiffLine>[];
  var oldLine = 0;
  var newLine = 0;

  for (final raw in rawDiff.split('\n')) {
    final m = headerRegex.firstMatch(raw);
    if (m != null) {
      if (current != null) hunks.add(current.copyWith(lines: lines));
      final oldStart = int.parse(m.group(1)!);
      final oldCount = int.tryParse(m.group(2) ?? '1') ?? 1;
      final newStart = int.parse(m.group(3)!);
      final newCount = int.tryParse(m.group(4) ?? '1') ?? 1;
      oldLine = oldStart;
      newLine = newStart;
      lines = [];
      current = DiffHunk(
        header: raw,
        oldStart: oldStart,
        oldCount: oldCount,
        newStart: newStart,
        newCount: newCount,
      );
      continue;
    }
    if (current == null) continue;
    if (raw.startsWith('+') && !raw.startsWith('+++')) {
      lines.add(
        DiffLine(
          kind: DiffLineKind.add,
          content: raw.substring(1),
          newLineNumber: newLine++,
        ),
      );
    } else if (raw.startsWith('-') && !raw.startsWith('---')) {
      lines.add(
        DiffLine(
          kind: DiffLineKind.delete,
          content: raw.substring(1),
          oldLineNumber: oldLine++,
        ),
      );
    } else if (raw.startsWith(' ')) {
      lines.add(
        DiffLine(
          kind: DiffLineKind.context,
          content: raw.substring(1),
          oldLineNumber: oldLine++,
          newLineNumber: newLine++,
        ),
      );
    }
  }
  if (current != null) hunks.add(current.copyWith(lines: lines));
  return hunks;
}
