import 'dart:io';

import 'package:path/path.dart' as p;

class ExternalToolService {
  static String? resolveIntelliJPath() {
    final home = Platform.environment['HOME'] ?? '';
    final toolbox =
        '$home/Library/Application Support/JetBrains/Toolbox/scripts/idea';
    if (File(toolbox).existsSync()) return toolbox;
    return null;
  }

  Future<bool> open({
    required String toolId,
    required String targetPath,
    String? projectRoot,
    int? line,
    int? column,
  }) async {
    final resolvedTarget = projectRoot != null && !p.isAbsolute(targetPath)
        ? p.normalize(p.join(projectRoot, targetPath))
        : targetPath;

    switch (toolId) {
      case 'idea':
        final ideaBin = resolveIntelliJPath() ?? 'idea';
        final args = <String>[
          if (line != null) ...['--line', '$line'],
          if (column != null) ...[
            '--column',
            '${(column - 1).clamp(0, 100000)}',
          ],
          resolvedTarget,
        ];
        await Process.start(
          ideaBin,
          args,
          runInShell: false,
          mode: ProcessStartMode.detached,
        );
        return true;

      case 'vscode':
        final targetWithLine = line != null
            ? '$resolvedTarget:$line'
            : resolvedTarget;
        await Process.start(
          'code',
          ['--goto', targetWithLine],
          runInShell: false,
          mode: ProcessStartMode.detached,
        );
        return true;

      case 'finder':
        await Process.start(
          'open',
          ['-R', resolvedTarget],
          runInShell: false,
          mode: ProcessStartMode.detached,
        );
        return true;

      default:
        await Process.start(
          toolId,
          [resolvedTarget],
          runInShell: false,
          mode: ProcessStartMode.detached,
        );
        return true;
    }
  }
}
