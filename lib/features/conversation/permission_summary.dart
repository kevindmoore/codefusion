import 'dart:convert';

class PermissionSummary {
  const PermissionSummary({required this.title, required this.detail});

  final String title;
  final String detail;

  static PermissionSummary fromPermission(String toolName, String description) {
    final extracted = _extractDetail(toolName, description);
    final lower = extracted.toLowerCase();
    final lowerTool = toolName.toLowerCase();

    final title = _inferTitle(lower, lowerTool);
    return PermissionSummary(title: title, detail: extracted);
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
