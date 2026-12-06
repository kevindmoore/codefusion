import 'dart:async';
import 'dart:io';

/// Watches the selected project's folder and calls [onChange] (debounced)
/// when files change, so Changed Files stays current. Build output, tool
/// caches and git object churn are ignored.
class ProjectDirWatcher {
  ProjectDirWatcher({required this.onChange});

  /// `gitChanged` is true when the change was inside `.git/` (a commit,
  /// checkout or stage), which needs a fresh baseline.
  final void Function({required bool gitChanged}) onChange;

  StreamSubscription<FileSystemEvent>? _sub;
  Timer? _debounce;

  /// Stops watching the previous folder and starts on [rootPath].
  void watch(String? rootPath) {
    stop();
    if (rootPath == null || !Directory(rootPath).existsSync()) return;
    _sub = Directory(rootPath).watch(recursive: true).listen((event) {
      final path = event.path;
      if (path.contains('/.dart_tool/') ||
          path.contains('/build/') ||
          path.contains('/.git/objects/') ||
          path.contains('/.git/logs/')) {
        return;
      }
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 450), () {
        onChange(gitChanged: path.contains('/.git/'));
      });
    }, onError: (_) {});
  }

  void stop() {
    _debounce?.cancel();
    _debounce = null;
    unawaited(_sub?.cancel());
    _sub = null;
  }
}
