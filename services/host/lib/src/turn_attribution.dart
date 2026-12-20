import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';

part 'turn_claim.dart';

/// Decides which changed files belong to a turn.
///
/// A turn's files are what changed in its folder between its start and end.
/// That is only right when nothing else wrote there meanwhile: with several
/// chats working in one project, a long turn would collect every other
/// chat's edits too. So turns are tracked per folder, and a turn that
/// overlapped another leaves out the files the other turns' edit tool calls
/// named. Files no turn named (changed by a shell command, say) stay with it.
class FolderTurns {
  final _active = <String, Set<TurnClaim>>{};

  /// Registers a turn running in [folder]. Overlap is recorded on both sides.
  TurnClaim begin(String folder) {
    final claim = TurnClaim._(this, folder);
    final others = _active.putIfAbsent(folder, () => {});
    for (final o in others) {
      claim._peers.add(o);
      o._peers.add(claim);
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

/// [path] relative to [folder], with `/` like git's paths. On Windows, tools
/// name files `C:\repo\a.txt`, and the drive and folders ignore case.
String _relative(String path, String folder) {
  final windows = Platform.isWindows;
  String slashes(String s) => windows ? s.replaceAll(r'\', '/') : s;
  final target = slashes(path);
  for (final root in {folder, _resolved(folder)}) {
    final r = slashes(root);
    final prefix = r.endsWith('/') ? r : '$r/';
    final inside = windows
        ? target.toLowerCase().startsWith(prefix.toLowerCase())
        : target.startsWith(prefix);
    if (inside) return target.substring(prefix.length);
  }
  return target;
}

String _resolved(String folder) {
  try {
    return Directory(folder).resolveSymbolicLinksSync();
  } catch (_) {
    return folder;
  }
}
