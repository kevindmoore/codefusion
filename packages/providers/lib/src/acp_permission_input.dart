import 'dart:convert';

/// Turns an ACP `session/request_permission` tool call into the tool name
/// and JSON input Claude Code uses (`Bash` + `{"command": ...}`, `Edit` +
/// `{"file_path": ...}`...), so the Host matches and remembers rules for ACP
/// providers (Gemini, Antigravity) exactly as it does for Claude.
///
/// Without this, the tool call's display title (such as `flutter test` or
/// `File lib/a.dart`) became the rule, which never matched a later request.
class AcpPermissionInput {
  const AcpPermissionInput._();

  static const _shells = {'bash', 'sh', 'zsh', '/bin/bash', '/bin/sh'};

  /// `(toolName, description)` where description is JSON tool input.
  static ({String toolName, String description}) fromToolCall(
    Map<String, Object?> toolCall,
  ) {
    final title = (toolCall['title'] as String?)?.trim() ?? '';
    final kind = switch (toolCall) {
      {'kind': final String kind} => kind,
      // Grok's first message about a call has its kind only in here.
      {'_meta': {'x.ai/tool': {'kind': 'write'}}} => 'edit',
      {'_meta': {'x.ai/tool': {'kind': final String kind}}} => kind,
      _ => '',
    };
    final raw = toolCall['rawInput'];
    final input = raw is Map
        ? raw.cast<String, Object?>()
        : <String, Object?>{};

    /// Every path the tool call names, in order and without repeats: its
    /// main path, a move's destination, then every `locations` entry.
    List<String> paths() {
      final found = <String>[];
      void add(Object? p) {
        if (p is String && p.isNotEmpty && !found.contains(p)) found.add(p);
      }

      // Antigravity names its inputs `Path`, `TargetFile`, `AbsolutePath`;
      // Grok reads a `target_file`.
      for (final key in const [
        'file_path', 'path', 'absolute_path', 'Path', 'TargetFile', //
        'AbsolutePath',
        'target_file',
        'source',
        'source_path',
        'old_path',
        'from',
        'destination', 'destination_path', 'new_path', 'target_path', 'to',
        'Destination', 'DestinationPath', 'TargetPath', 'NewPath',
      ]) {
        add(input[key]);
      }
      final locations = toolCall['locations'];
      if (locations is List) {
        for (final l in locations) {
          if (l is Map) add(l['path']);
        }
      }
      return found;
    }

    ({String toolName, String description}) result(
      String tool,
      Map<String, Object?> json,
    ) => (toolName: tool, description: jsonEncode(json));

    // Antigravity's run_command sends `CommandLine`; its title can be a
    // summary, which would never match a saved rule.
    final command = _command(input['command'] ?? input['CommandLine']);
    if (kind == 'execute' || (kind.isEmpty && command != null)) {
      return result('Bash', {'command': command ?? title});
    }
    final allPaths = paths();
    // A move touches its source and its destination; without both it cannot
    // be checked against path rules, so it falls through to its title. Other
    // kinds touch one file (their `locations` may repeat it symlink-resolved).
    final filePaths = kind == 'move' ? allPaths : allPaths.take(1).toList();
    final known = kind == 'move' ? filePaths.length >= 2 : filePaths.isNotEmpty;
    if (known && const {'edit', 'delete', 'move', 'read'}.contains(kind)) {
      // `file_paths` (PermissionRuleMatcher.extraPathsKey) lists every
      // other path; each must be covered by a rule.
      return result(kind == 'read' ? 'Read' : 'Edit', {
        'file_path': filePaths.first,
        if (filePaths.length > 1) 'file_paths': filePaths.sublist(1),
      });
    }
    final url = input['url'];
    if (kind == 'fetch' && url is String) {
      return result('WebFetch', {'url': url});
    }
    // Anything else keeps its title as the tool name, as before.
    return result(title.isEmpty ? 'Tool' : title, input);
  }

  /// A command given as a string, or as argv (`["bash", "-lc", "cmd"]`).
  static String? _command(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    if (value is List) {
      final argv = value.whereType<String>().toList();
      if (argv.length >= 3 &&
          _shells.contains(argv[0]) &&
          (argv[1] == '-c' || argv[1] == '-lc')) {
        return argv.sublist(2).join(' ');
      }
      if (argv.isNotEmpty) return argv.join(' ');
    }
    return null;
  }
}
