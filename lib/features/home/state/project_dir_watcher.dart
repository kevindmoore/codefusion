import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;

/// Watches the selected project's folder and calls [onChange] (debounced)
/// when files change, so Changed Files stays current. Build output, tool
/// caches and git object churn are ignored.
class ProjectDirWatcher {
  ProjectDirWatcher({required this.onChange, this.onTreeChange});

  /// `gitChanged` is true when the change was inside `.git/` (a commit,
  /// checkout or stage), which needs a fresh baseline.
  final void Function({required bool gitChanged}) onChange;

  /// Any file added, removed or changed outside `.git/` and `.dart_tool/`,
  /// build output included (debounced): the Files panel lists those too.
  final void Function()? onTreeChange;

  StreamSubscription<FileSystemEvent>? _sub;
  Timer? _debounce;
  Timer? _treeDebounce;

  /// Stops watching the previous folder and starts on [rootPath].
  void watch(String? rootPath) {
    stop();
    if (rootPath == null || !Directory(rootPath).existsSync()) return;
    _sub = Directory(rootPath)
        .watch(recursive: true)
        .listen((e) => handlePath(e.path), onError: (_) {});
  }

  /// Sorts one changed [path] into a Files refresh, a change-list refresh,
  /// both or neither.
  @visibleForTesting
  void handlePath(String path) {
    if (onTreeChange != null &&
        !path.contains('/.git/') &&
        !path.contains('/.dart_tool/')) {
      _treeDebounce?.cancel();
      _treeDebounce = Timer(const Duration(milliseconds: 450), () {
        onTreeChange!();
      });
    }
    // The folders themselves count too: a write inside one also reports
    // the folder.
    if (path.contains('/.dart_tool/') ||
        path.endsWith('/.dart_tool') ||
        path.contains('/build/') ||
        path.endsWith('/build') ||
        path.contains('/.git/objects/') ||
        path.contains('/.git/logs/')) {
      return;
    }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      onChange(gitChanged: path.contains('/.git/'));
    });
  }

  void stop() {
    _debounce?.cancel();
    _debounce = null;
    _treeDebounce?.cancel();
    _treeDebounce = null;
    unawaited(_sub?.cancel());
    _sub = null;
  }
}
