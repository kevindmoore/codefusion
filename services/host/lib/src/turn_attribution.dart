import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';

/// Decides which changed files belong to a turn.
///
/// A turn's files are what changed in its folder between its start and end.
/// That is only right when nothing else wrote there meanwhile: with several
/// chats working in one project, a long turn would collect every other
/// chat's edits too. So turns are tracked per folder, and a turn that
/// overlapped another keeps only the files its own edit tool calls named.
class FolderTurns {
  final _active = <String, Set<TurnClaim>>{};

  /// Registers a turn running in [folder]. Overlap is recorded on both sides.
  TurnClaim begin(String folder) {
    final claim = TurnClaim._(this, folder);
    final others = _active.putIfAbsent(folder, () => {});
    if (others.isNotEmpty) {
      claim.overlapped = true;
      for (final o in others) {
        o.overlapped = true;
      }
    }
    others.add(claim);
    return claim;
  }

  void _end(TurnClaim claim) {
    final set = _active[claim.folder];
    set?.remove(claim);
    if (set != null && set.isEmpty) _active.remove(claim.folder);
  }
}

class TurnClaim {
  TurnClaim._(this._owner, this.folder);

  final FolderTurns _owner;
  final String folder;

  /// Another turn ran in the same folder at some point during this one.
  bool overlapped = false;

  /// Paths (relative to [folder]) this turn's edit tool calls named.
  final edited = <String>{};

  void end() => _owner._end(this);

  /// Records the file an edit-type tool call targets, if any.
  void noteToolCall(String? toolName, String? toolInput) {
    edited.addAll(editedPaths(toolName, toolInput, folder));
  }

  /// This turn's files out of [windowFiles], everything that changed in the
  /// folder while it ran.
  List<GitChangedFile> attribute(List<GitChangedFile> windowFiles) => overlapped
      ? [
          for (final f in windowFiles)
            if (edited.contains(f.path)) f,
        ]
      : windowFiles;
}

/// Files an edit-type tool call changes, relative to [folder]. Read-only
/// tools (read, view, search) name files too, so they are skipped.
Set<String> editedPaths(String? toolName, String? toolInput, String folder) {
  final name = (toolName ?? '').toLowerCase();
  if (name.contains('read') ||
      name.contains('view') ||
      name.contains('grep') ||
      name.contains('glob') ||
      name.contains('search')) {
    return const {};
  }
  final input = (toolInput ?? '').trim();
  final paths = <String>{};

  // A patch (Codex apply_patch) lists each file it touches.
  for (final m in RegExp(
    r'^\*\*\* (?:Update|Add|Delete) File: (.+)$',
    multiLine: true,
  ).allMatches(input)) {
    paths.add(m.group(1)!.trim());
  }

  final isEdit = const [
    'edit',
    'write',
    'notebook',
    'create',
    'replace',
    'patch',
    'delete',
  ].any(name.contains);
  if (isEdit && input.startsWith('{')) {
    try {
      final json = jsonDecode(input);
      if (json is Map) {
        final raw = json['rawInput'];
        for (final p in [
          json['file_path'],
          json['path'],
          json['notebook_path'],
          json['TargetFile'],
          if (raw is Map) raw['path'],
          if (raw is Map) raw['file_path'],
        ]) {
          if (p is String && p.trim().isNotEmpty) paths.add(p.trim());
        }
      }
    } catch (_) {
      // Not JSON: nothing more to find.
    }
  }
  return {for (final p in paths) _relative(p, folder)};
}

String _relative(String path, String folder) {
  for (final root in {folder, _resolved(folder)}) {
    final prefix = root.endsWith('/') ? root : '$root/';
    if (path.startsWith(prefix)) return path.substring(prefix.length);
  }
  return path;
}

String _resolved(String folder) {
  try {
    return Directory(folder).resolveSymbolicLinksSync();
  } catch (_) {
    return folder;
  }
}
