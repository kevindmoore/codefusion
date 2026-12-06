import 'dart:convert';

import 'package:codefusion/features/conversation/permission_summary.dart';
import 'package:codefusion/features/home/state/chat_entry.dart';
import 'package:core/core.dart';

/// Works out which changed files the latest turn touched from the transcript
/// itself, for turns the Host has no saved list for (it was restarted, or the
/// turn ran before lists were kept).
///
/// Every Edit and Write tool call in the transcript names its file. This
/// looks at the calls after the user's last message, and keeps those whose
/// file is among [changed]. Changes made another way, such as a shell
/// command, leave no trace there; if nothing is found, this returns null so
/// the caller does not claim the turn changed nothing.
List<GitChangedFile>? turnFilesFromTranscript({
  required List<ChatEntry> entries,
  required List<GitChangedFile> changed,
  required String? projectRoot,
}) {
  final lastUser = entries.lastIndexWhere((e) => e.role == 'user');
  final edited = <String>{};
  for (final e in entries.skip(lastUser + 1)) {
    if (e.role != 'tool') continue;
    final title = PermissionSummary.summarizeTool(e.text, e.toolDetails).title;
    if (!title.startsWith('Edited ') && !title.startsWith('Wrote ')) continue;
    final path = _pathOf(e.toolDetails);
    if (path != null) edited.add(_relative(path, projectRoot));
  }
  if (edited.isEmpty) return null;
  final files = [
    for (final f in changed)
      if (edited.contains(f.path)) f,
  ];
  return files.isEmpty ? null : files;
}

String? _pathOf(String? toolDetails) {
  final raw = (toolDetails ?? '').trim();
  if (!raw.startsWith('{')) return null;
  try {
    final json = jsonDecode(raw);
    if (json is! Map) return null;
    final rawInput = json['rawInput'];
    final path =
        json['file_path'] ??
        json['path'] ??
        json['TargetFile'] ??
        (rawInput is Map ? rawInput['path'] : null);
    return path is String && path.trim().isNotEmpty ? path.trim() : null;
  } catch (_) {
    return null;
  }
}

String _relative(String path, String? root) {
  if (root == null || root.isEmpty) return path;
  final prefix = root.endsWith('/') ? root : '$root/';
  return path.startsWith(prefix) ? path.substring(prefix.length) : path;
}
