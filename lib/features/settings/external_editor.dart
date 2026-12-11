import 'package:core/core.dart';
import 'package:core/io.dart';
import 'package:file_selector/file_selector.dart';

/// The editor files open in, stored on the project as a tool id the Host
/// understands: `idea`, `vscode`, or `app:<path to an .app>` for an
/// application the user picked.
abstract final class ExternalEditor {
  static const intellij = 'idea';
  static const vscode = 'vscode';
  static const appPrefix = 'app:';

  /// The built-in choices, which can open a file at a line.
  static const presets = {intellij: 'IntelliJ IDEA', vscode: 'VS Code'};

  /// The tool id to open [project]'s files with. Unset, unknown, and the old
  /// "Finder" choice (Finder is not an editor) fall back to IntelliJ IDEA.
  static String toolIdFor(Project? project) {
    final id = project?.preferredExternalEditor;
    if (id == null) return intellij;
    if (presets.containsKey(id) || id.startsWith(appPrefix)) return id;
    return intellij;
  }

  /// The name to show for [toolId]: a preset's name, or the picked app's
  /// file name without `.app` / `.exe`.
  static String label(String toolId) {
    if (presets[toolId] case final name?) return name;
    if (toolId.startsWith(appPrefix)) {
      // Split on both separators: a Windows path may be shown on a Mac or
      // a phone.
      final file = toolId.substring(appPrefix.length).split(_separators).last;
      final lower = file.toLowerCase();
      return lower.endsWith('.app') || lower.endsWith('.exe')
          ? file.substring(0, file.length - 4)
          : file;
    }
    return toolId;
  }

  static final _separators = RegExp(r'[/\\]');

  /// The tool id for an application at [appPath].
  static String forApplication(String appPath) => '$appPrefix$appPath';

  /// Asks the user to pick an application; returns its path, or null when
  /// cancelled. Replaceable in tests.
  static Future<String?> Function() pickApplication = _pickApplication;

  static Future<String?> _pickApplication() async {
    final platform = PlatformCommands.current;
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: 'Applications',
          // Windows: only programs; the Host refuses batch files and
          // script interpreters (see ExternalToolService.applicationPath).
          extensions: platform.env.isWindows
              ? const ['exe']
              : platform.applicationExtensions,
          uniformTypeIdentifiers: const ['com.apple.application-bundle'],
        ),
      ],
      initialDirectory: platform.applicationsFolder,
      confirmButtonText: 'Use as Editor',
    );
    return file?.path;
  }
}
