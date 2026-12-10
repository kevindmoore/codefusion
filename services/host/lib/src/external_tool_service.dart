import 'dart:io';

import 'package:core/io.dart';
import 'package:path/path.dart' as p;

class ExternalToolService {
  static const supportedTools = {'idea', 'vscode', 'finder'};

  /// Prefix of a tool id naming an application the user picked, as
  /// `app:/Applications/Zed.app`.
  static const appPrefix = 'app:';

  /// The application bundle an `app:` tool id names, or null when [toolId]
  /// is not one. Only an absolute path to an existing `.app` bundle counts,
  /// so a client can never make the Host run an arbitrary program.
  static String? applicationPath(String toolId) {
    if (!toolId.startsWith(appPrefix)) return null;
    final path = toolId.substring(appPrefix.length);
    if (!p.isAbsolute(path) || p.normalize(path) != path) return null;
    if (p.extension(path).toLowerCase() != '.app') return null;
    if (!Directory(path).existsSync()) return null;
    return path;
  }

  static String? resolveIntelliJPath() {
    final toolbox = PlatformEnv.current.inHome([
      'Library',
      'Application Support',
      'JetBrains',
      'Toolbox',
      'scripts',
      'idea',
    ]);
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

    // An application the user chose: macOS opens the file in it. Line
    // numbers have no common form across apps, so they are not passed.
    final app = applicationPath(toolId);
    if (app != null) {
      await Process.start(
        'open',
        ['-a', app, resolvedTarget],
        runInShell: false,
        mode: ProcessStartMode.detached,
      );
      return true;
    }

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
        // Never treat a client-supplied id as an executable name.
        throw ArgumentError.value(
          toolId,
          'toolId',
          'Unknown external tool (expected one of: $supportedTools, '
              'or $appPrefix followed by an installed .app)',
        );
    }
  }
}
