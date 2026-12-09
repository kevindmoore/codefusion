import 'dart:io';

import 'package:path/path.dart' as p;

/// Finds where an absolute path really points once symlinks are followed,
/// so a permission rule for a folder cannot be stretched through a symlink
/// inside it (`project/keys -> ~/.ssh`).
///
/// The path itself may not exist yet (a `Write` creates it): the deepest
/// part that exists is resolved and the rest appended. A dangling symlink
/// on the way is followed to its target, since writing through it creates
/// the target.
class SymlinkResolver {
  const SymlinkResolver._();

  static const _maxLinks = 40;

  /// The real location of the absolute [path], or `null` when it cannot be
  /// worked out (a symlink loop, an unreadable folder). Callers treat `null`
  /// as "not covered".
  static String? resolve(String path) {
    if (!p.isAbsolute(path)) return null;
    try {
      return _resolve(p.normalize(path), 0);
    } on FileSystemException {
      return null;
    }
  }

  static String? _resolve(String path, int links) {
    if (links > _maxLinks) return null;
    var existing = path;
    final tail = <String>[];
    while (FileSystemEntity.typeSync(existing, followLinks: false) ==
        FileSystemEntityType.notFound) {
      final parent = p.dirname(existing);
      if (parent == existing) return path;
      tail.insert(0, p.basename(existing));
      existing = parent;
    }
    String resolved;
    try {
      resolved = Directory(existing).resolveSymbolicLinksSync();
    } on FileSystemException {
      if (!FileSystemEntity.isLinkSync(existing)) rethrow;
      // A dangling link: follow it to where it would create the file.
      final target = Link(existing).targetSync();
      final absolute = p.isAbsolute(target)
          ? target
          : p.join(p.dirname(existing), target);
      return _resolve(p.normalize(p.joinAll([absolute, ...tail])), links + 1);
    }
    return tail.isEmpty ? resolved : p.joinAll([resolved, ...tail]);
  }
}
