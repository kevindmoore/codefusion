import 'dart:io';

import 'package:codefusion_host/src/git_engine.dart';
import 'package:core/io.dart';
import 'package:path/path.dart' as p;
import 'package:persistence/persistence.dart';

/// Confines client-supplied filesystem paths to registered projects.
///
/// Allowed roots are every project root, every conversation worktree, and
/// every git worktree of a registered project. A path is allowed when, after
/// resolving symlinks, it is a root or lies inside one. Paths containing `..`
/// are rejected outright so lexical and on-disk resolution can never differ.
class HostPathPolicy {
  HostPathPolicy({required this.rootsProvider});

  factory HostPathPolicy.forHost({
    required CodeFusionDatabase db,
    required GitEngine gitEngine,
  }) => HostPathPolicy(
    rootsProvider: () async {
      final roots = <String>[];
      for (final project in await db.listProjects()) {
        roots.add(project.rootPath);
        for (final conv in await db.listConversations(project.id)) {
          final wt = conv.worktreePath;
          if (wt != null && wt.isNotEmpty) roots.add(wt);
        }
        try {
          for (final wt in await gitEngine.listWorktrees(project.rootPath)) {
            roots.add(wt.path);
          }
        } catch (_) {
          // Not a git repo (or git missing): the project root still counts.
        }
      }
      return roots;
    },
  );

  final Future<List<String>> Function() rootsProvider;

  /// Returns [path] as an absolute path (joined to [relativeTo] when
  /// relative) if it is inside an allowed root; throws [StateError]
  /// otherwise.
  Future<String> requireAllowed(String path, {String? relativeTo}) async {
    final absolute = _absolute(path, relativeTo);
    final target = canonicalize(absolute);
    for (final root in await rootsProvider()) {
      if (_isInside(target, canonicalize(root))) return absolute;
    }
    throw StateError('Access denied: $path is outside registered projects');
  }

  /// Like [requireAllowed] but [path] must also stay inside [baseDir]
  /// (used for repository-relative file paths).
  static String requireInside(String baseDir, String path) {
    final absolute = _absolute(path, baseDir);
    if (!_isInside(canonicalize(absolute), canonicalize(baseDir))) {
      throw StateError('Access denied: $path is outside $baseDir');
    }
    return absolute;
  }

  /// Validates a directory being registered as a project root: absolute, no
  /// `..`, and neither the filesystem root nor the home directory (either
  /// would expose every file through the project-scoped endpoints).
  static String requireProjectRoot(String path) {
    final absolute = _absolute(path, null);
    final canonical = canonicalize(absolute);
    final home = PlatformEnv.current.home;
    if (canonical == p.rootPrefix(canonical) ||
        (home.isNotEmpty && canonical == canonicalize(home))) {
      throw ArgumentError.value(
        path,
        'rootPath',
        'A project root cannot be / or the home directory',
      );
    }
    return absolute;
  }

  /// A revision argument for git (`baseSha`, branch names). Rejects values
  /// git would parse as an option, such as `--output=/some/file`.
  static String requireRevision(String value, String name) {
    if (value.isEmpty ||
        value.startsWith('-') ||
        value.contains(RegExp(r'[\s\x00-\x1f\x7f]'))) {
      throw ArgumentError.value(value, name, 'Invalid git revision or name');
    }
    return value;
  }

  /// Resolves symlinks for the longest existing prefix of [path] and appends
  /// the not-yet-existing remainder unchanged.
  static String canonicalize(String path) {
    var current = p.normalize(path);
    final tail = <String>[];
    while (true) {
      final exists =
          FileSystemEntity.typeSync(current, followLinks: false) !=
          FileSystemEntityType.notFound;
      if (exists) {
        final resolved = File(current).resolveSymbolicLinksSync();
        return tail.isEmpty
            ? resolved
            : p.joinAll([resolved, ...tail.reversed]);
      }
      final parent = p.dirname(current);
      if (parent == current) return p.normalize(path);
      tail.add(p.basename(current));
      current = parent;
    }
  }

  static bool _isInside(String target, String root) =>
      target == root || p.isWithin(root, target);

  static String _absolute(String path, String? relativeTo) {
    if (path.isEmpty) throw ArgumentError.value(path, 'path', 'Empty path');
    for (final part in [path, ?relativeTo]) {
      if (p.split(part).contains('..')) {
        throw StateError('Access denied: $part contains ".."');
      }
    }
    if (p.isAbsolute(path)) return path;
    if (relativeTo == null || !p.isAbsolute(relativeTo)) {
      throw ArgumentError.value(path, 'path', 'Path must be absolute');
    }
    return p.join(relativeTo, path);
  }
}
