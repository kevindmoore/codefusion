import 'dart:convert';

import 'package:core/core.dart';

class PermissionSummary {
  const PermissionSummary({
    required this.title,
    required this.detail,
    this.readPath,
  });

  final String title;
  final String detail;

  /// The file a Read/View tool call opened; null for every other tool.
  final String? readPath;

  static PermissionSummary fromPermission(String toolName, String description) {
    final extracted = _extractDetail(toolName, description);
    final lower = extracted.toLowerCase();
    final lowerTool = toolName.toLowerCase();

    final title = _inferTitle(lower, lowerTool);
    return PermissionSummary(title: title, detail: extracted);
  }

  static PermissionSummary summarizeTool(String rawTitle, String? toolInput) {
    final toolName = rawTitle
        .replaceFirst(RegExp(r'^Used tool:\s*'), '')
        .trim();
    final lowerTool = toolName.toLowerCase();
    final input = (toolInput ?? '').trim();

    Map<String, Object?>? jsonInput;
    if (input.startsWith('{')) {
      try {
        final decoded = jsonDecode(input);
        if (decoded is Map) jsonInput = decoded.cast<String, Object?>();
      } catch (_) {}
    }

    final filePath =
        (jsonInput?['file_path'] ??
                jsonInput?['path'] ??
                jsonInput?['TargetFile'] ??
                (jsonInput?['rawInput'] is Map
                    ? (jsonInput!['rawInput'] as Map)['path']
                    : null))
            as String?;
    if (filePath != null && filePath.trim().isNotEmpty) {
      final base = FileNames.of(filePath.trim());
      final isRead = lowerTool.contains('read') || lowerTool.contains('view');
      final verb = isRead
          ? 'Read'
          : (lowerTool.contains('write') ? 'Wrote' : 'Edited');
      return PermissionSummary(
        title: '$verb $base',
        readPath: isRead ? filePath.trim() : null,
        detail: input.isNotEmpty ? input : filePath,
      );
    }

    final pattern =
        (jsonInput?['pattern'] ?? jsonInput?['query'] ?? jsonInput?['Query'])
            as String?;
    if (pattern != null && pattern.trim().isNotEmpty) {
      return PermissionSummary(
        title: 'Searched "${pattern.trim()}"',
        detail: input,
      );
    }

    final cmd =
        (jsonInput?['command'] ??
                jsonInput?['cmd'] ??
                jsonInput?['CommandLine'] ??
                (jsonInput?['rawInput'] is Map
                    ? (jsonInput!['rawInput'] as Map)['command']
                    : null))
            as String?;
    final desc = jsonInput?['description'] as String?;
    if (desc != null && desc.trim().isNotEmpty) {
      return PermissionSummary(title: desc.trim(), detail: cmd ?? input);
    }
    if (cmd != null && cmd.trim().isNotEmpty) {
      final cleanCmd = cmd.trim().replaceAll(RegExp(r'\s+'), ' ');
      final inferred = _inferTitle(cleanCmd.toLowerCase(), lowerTool);
      final title = inferred == 'Run shell command'
          ? 'Ran: ${cleanCmd.length > 48 ? '${cleanCmd.substring(0, 48)}...' : cleanCmd}'
          : inferred;
      return PermissionSummary(title: title, detail: cmd.trim());
    }

    if (input.isNotEmpty) {
      final summary = fromPermission(toolName, input);
      return PermissionSummary(title: summary.title, detail: input);
    }
    return PermissionSummary(
      title: toolName.isNotEmpty ? toolName : 'Tool call',
      detail: '',
    );
  }

  static String _extractDetail(String toolName, String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final input = decoded['rawInput'];
          if (input is Map) {
            final cmd = input['command'] ?? input['cmd'];
            if (cmd is String && cmd.trim().isNotEmpty) return cmd.trim();
            final path = input['path'] ?? input['file_path'];
            if (path is String && path.trim().isNotEmpty) return path.trim();
          }
          final topCmd = decoded['command'] ?? decoded['cmd'];
          if (topCmd is String && topCmd.trim().isNotEmpty) {
            return topCmd.trim();
          }
          final topPath = decoded['file_path'] ?? decoded['path'];
          if (topPath is String && topPath.trim().isNotEmpty) {
            return topPath.trim();
          }
          final title = decoded['title'];
          if (title is String && title.trim().isNotEmpty) return title.trim();
        }
      } catch (_) {}
    }
    return trimmed.isNotEmpty ? trimmed : toolName;
  }

  static String _inferTitle(String cmd, String tool) {
    if (cmd.contains('git merge')) return 'Merge Git branch';
    if (cmd.contains('git worktree remove') || cmd.contains('git branch -d')) {
      return 'Clean up Git worktree or branch';
    }
    if (cmd.contains('git worktree')) return 'Manage Git worktrees';
    if (cmd.contains('git rebase')) return 'Rebase Git branch';
    if (cmd.contains('git checkout') || cmd.contains('git switch')) {
      return 'Switch Git branch';
    }
    if (cmd.contains('git commit')) return 'Create Git commit';
    if (cmd.contains('git push')) return 'Push Git changes';
    if (cmd.contains('git status') ||
        cmd.contains('git log') ||
        cmd.contains('git diff')) {
      return 'Inspect Git status & history';
    }
    if (cmd.contains('flutter test') || cmd.contains('dart test')) {
      return 'Run tests';
    }
    if (cmd.contains('flutter analyze') || cmd.contains('dart analyze')) {
      return 'Run static analysis';
    }
    if (cmd.contains('rm ') || cmd.contains('delete')) {
      return 'Delete files';
    }
    if (tool.contains('edit') || tool.contains('write')) {
      return 'Modify files';
    }
    if (tool.contains('read') || cmd.startsWith('cat ')) {
      return 'Read files';
    }
    if (tool.contains('bash') ||
        tool.contains('exec') ||
        tool.contains('shell') ||
        cmd.contains('&&')) {
      return 'Run shell command';
    }
    return tool.isNotEmpty ? 'Run $tool' : 'Tool permission';
  }
}
