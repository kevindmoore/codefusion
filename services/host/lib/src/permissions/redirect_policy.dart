import 'package:codefusion_host/src/permissions/shell_command_parser.dart';
import 'package:codefusion_host/src/permissions/symlink_resolver.dart';

/// Which files a shell redirection (`> out.txt`, `< in.txt`) may touch
/// without its own permission prompt: files inside the project, and scratch
/// files under `/tmp`. Claude already edits project files without asking
/// (`acceptEdits`), so `cat > lib/a.dart <<EOF` should not ask either.
///
/// Anything it cannot be sure of stays a prompt: variables, globs, `..`,
/// `~user`, the `.git` folder, or a relative path after a `cd` that may
/// have left the project.
class RedirectPolicy {
  const RedirectPolicy._();

  static const _scratch = ['/tmp/', '/private/tmp/'];

  /// Whether every redirect in [commands] is a safe place, given the
  /// project at [root].
  static bool allSafe(
    List<ShellSimpleCommand> commands, {
    required String? root,
    String? home,
  }) {
    final targets = [for (final c in commands) ...c.redirects];
    if (targets.isEmpty) return true;
    final staysInside = _cwdStaysInside(commands, root);
    return targets.every(
      (t) => isSafe(t, root: root, home: home, relativeOk: staysInside),
    );
  }

  /// Whether [target] is inside [root] or a scratch folder. A relative
  /// [target] counts only when [relativeOk] (the shell is still in the
  /// project).
  static bool isSafe(
    String target, {
    required String? root,
    String? home,
    bool relativeOk = true,
  }) {
    if (target.isEmpty || RegExp(r'[$`*?\[\]{}]').hasMatch(target)) {
      return false;
    }
    var path = target;
    if (path.startsWith('~/') && home != null) {
      path = '$home${path.substring(1)}';
    }
    if (path.startsWith('~')) return false;
    final segments = path.split('/');
    if (segments.contains('..') || segments.contains('.git')) return false;
    if (!path.startsWith('/')) {
      if (!relativeOk || root == null) return false;
      return _landsInside('${_withSlash(root)}$path', root);
    }
    final base = root == null ? null : _withSlash(root);
    if (!(base != null && path.startsWith(base)) &&
        !_scratch.any(path.startsWith)) {
      return false;
    }
    return _landsInside(path, root);
  }

  /// Whether [path], once symlinks are followed, is still inside [root] or
  /// a scratch folder: `> link/x` with `link -> ~/.ssh` is not. A relative
  /// target is checked against [root] even after a `cd` into a subfolder.
  static bool _landsInside(String path, String? root) {
    final resolved = SymlinkResolver.resolve(path);
    if (resolved == null) return false;
    final realRoot = root == null ? null : SymlinkResolver.resolve(root);
    if (realRoot != null && resolved.startsWith(_withSlash(realRoot))) {
      return true;
    }
    return _scratch.any(
      (s) =>
          resolved.startsWith(s) ||
          resolved.startsWith(_withSlash(SymlinkResolver.resolve(s) ?? s)),
    );
  }

  /// `false` if a `cd`/`pushd`/`popd` may have moved the shell out of the
  /// project, which would make a relative redirect land somewhere else.
  static bool _cwdStaysInside(List<ShellSimpleCommand> commands, String? root) {
    for (final c in commands) {
      if (c.name == 'popd') return false;
      if (c.name != 'cd' && c.name != 'pushd') continue;
      final arg = c.text.substring(c.name.length).trim();
      if (arg.isEmpty || arg.startsWith('-') || arg.startsWith('~')) {
        return false;
      }
      if (RegExp(r'[$`*?]').hasMatch(arg) || arg.contains(' ')) return false;
      final clean = arg.replaceAll(RegExp('["\']'), '');
      if (clean.split('/').contains('..')) return false;
      if (clean.startsWith('/') &&
          (root == null || !_withSlash(clean).startsWith(_withSlash(root)))) {
        return false;
      }
    }
    return true;
  }

  static String _withSlash(String p) => p.endsWith('/') ? p : '$p/';
}
