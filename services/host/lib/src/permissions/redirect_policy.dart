import 'package:codefusion_host/src/permissions/permission_path.dart';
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

  static final _varRef = RegExp(
    r'\$\{([A-Za-z_][A-Za-z0-9_]*)\}|\$([A-Za-z_][A-Za-z0-9_]*)',
  );

  /// Whether every redirect in [commands] is a safe place, given the
  /// project at [root]. Plain local [assignments] (`B=$PWD/build/out`) and
  /// `$PWD` (when the shell stays in [root]) are expanded before checking.
  static bool allSafe(
    List<ShellSimpleCommand> commands, {
    required String? root,
    String? home,
    Map<String, String> assignments = const {},
  }) {
    final targets = [for (final c in commands) ...c.redirects];
    if (targets.isEmpty) return true;
    final staysInside = _cwdStaysInside(commands, root);
    final vars = <String, String>{
      if (staysInside && root != null) 'PWD': PermissionPath.slashes(root),
      ...assignments,
    };
    return targets.every(
      (t) => isSafe(
        _expandVars(t, vars),
        root: root,
        home: home,
        relativeOk: staysInside,
      ),
    );
  }

  /// Expands `$VAR` and `${VAR}` using [vars] (up to 3 passes for chained
  /// assignments like `B=$PWD/build` -> `$B/out.log`). Unknown variables stay
  /// unexpanded so [isSafe] still rejects them.
  static String _expandVars(String target, Map<String, String> vars) {
    if (vars.isEmpty || !target.contains(r'$')) return target;
    var current = target;
    for (var pass = 0; pass < 3 && current.contains(r'$'); pass++) {
      var changed = false;
      current = current.replaceAllMapped(_varRef, (m) {
        final name = m.group(1) ?? m.group(2)!;
        final replacement = vars[name];
        if (replacement == null) return m.group(0)!;
        changed = true;
        return replacement;
      });
      if (!changed) break;
    }
    return current;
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
    // A backslash is a shell escape, so the file it names is unclear.
    if (target.isEmpty || RegExp(r'[$`*?\[\]{}\\]').hasMatch(target)) {
      return false;
    }
    root = root == null ? null : PermissionPath.slashes(root);
    home = home == null ? null : PermissionPath.slashes(home);
    var path = target;
    if (path.startsWith('~/') && home != null) {
      path = '$home${path.substring(1)}';
    }
    if (path.startsWith('~')) return false;
    final segments = path.split('/');
    if (segments.contains('..') || segments.contains('.git')) return false;
    if (!PermissionPath.isAbsolute(path)) {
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
    // Compared as text, so on Windows a difference in case asks.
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
    root = root == null ? null : PermissionPath.slashes(root);
    for (final c in commands) {
      if (c.name == 'popd') return false;
      if (c.name != 'cd' && c.name != 'pushd') continue;
      final arg = c.text.substring(c.name.length).trim();
      if (arg.isEmpty || arg.startsWith('-') || arg.startsWith('~')) {
        return false;
      }
      if (RegExp(r'[$`*?\\]').hasMatch(arg) || arg.contains(' ')) return false;
      final clean = arg.replaceAll(RegExp('["\']'), '');
      if (clean.split('/').contains('..')) return false;
      if (PermissionPath.isAbsolute(clean) &&
          (root == null || !_withSlash(clean).startsWith(_withSlash(root)))) {
        return false;
      }
    }
    return true;
  }

  static String _withSlash(String p) => p.endsWith('/') ? p : '$p/';
}
