import 'package:codefusion_host/src/permissions/permission_path.dart';
import 'package:codefusion_host/src/permissions/shell_command_parser.dart';
import 'package:codefusion_host/src/permissions/shell_variables.dart';
import 'package:codefusion_host/src/permissions/symlink_resolver.dart';

/// Which files a shell redirection (`> out.txt`, `< in.txt`) may touch
/// without its own permission prompt: files inside the project, and scratch
/// files under `/tmp`. Claude already edits project files without asking
/// (`acceptEdits`), so `cat > lib/a.dart <<EOF` should not ask either.
///
/// Anything it cannot be sure of stays a prompt: variables, globs, `..`,
/// `~user`, the `.git` folder, or a relative path after a `cd` to anywhere
/// but the project or a scratch folder.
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
    ShellVariables? variables,
  }) => unsafeTargets(
    commands,
    root: root,
    home: home,
    assignments: assignments,
    variables: variables,
  ).isEmpty;

  /// The redirect targets that are not in a safe place: absolute paths where
  /// that is known, otherwise as written. [variables] tells which ones can be
  /// part of a file name (see [_numberedFile]); without it none can.
  static List<String> unsafeTargets(
    List<ShellSimpleCommand> commands, {
    required String? root,
    String? home,
    Map<String, String> assignments = const {},
    ShellVariables? variables,
  }) {
    final targets = [for (final c in commands) ...c.redirects];
    if (targets.isEmpty) return const [];
    final dirs = _workingDirs(
      commands,
      root: root,
      home: home,
      vars: assignments,
    );
    final base = root == null ? null : PermissionPath.slashes(root);
    final staysInside =
        base != null &&
        dirs != null &&
        dirs.every((d) => _withSlash(d).startsWith(_withSlash(base)));
    final vars = <String, String>{if (staysInside) 'PWD': base, ...assignments};
    final unsafe = <String>[];
    for (final t in targets) {
      final target = _numberedFile(_expandVars(t, vars), variables);
      final fixed = PermissionPath.isAbsolute(target) || target.startsWith('~');
      final places = fixed || dirs == null
          ? [target]
          : [for (final d in dirs) '${_withSlash(d)}$target'];
      final safe =
          target.isNotEmpty &&
          (fixed || dirs != null) &&
          places.every((p) => isSafe(p, root: root, home: home));
      if (!safe) unsafe.addAll(places);
    }
    return unsafe;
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

  /// `build/run_$i.log` as `build/run_0.log`: a variable that is only part
  /// of the file's own name does not change its folder, as long as no value
  /// it can have holds a `/` (`build$x` with `x=/../../etc/hosts`).
  static String _numberedFile(String target, ShellVariables? variables) {
    final slash = target.lastIndexOf('/');
    final name = target.substring(slash + 1);
    final plain = name.replaceAllMapped(
      _varRef,
      (m) => variables?.holdsNoSlash(m[1] ?? m[2]!) ?? false ? '0' : m[0]!,
    );
    return plain == name || name.replaceAll(_varRef, '').isEmpty
        ? target
        : '${target.substring(0, slash + 1)}$plain';
  }

  /// The folder to offer in an `Edit(folder/**)` rule for [target], or `null`
  /// when that would be too much: the home folder itself, anything hidden,
  /// or anywhere outside home.
  static String? folderToOffer(String target, String? home) {
    if (home == null) return null;
    final base = PermissionPath.slashes(home);
    var path = target;
    if (path.startsWith('~/')) path = '$base${path.substring(1)}';
    final slash = path.lastIndexOf('/');
    if (slash < 0 || RegExp(r'[$`*?\[\]{}\\]').hasMatch(path)) return null;
    final folder = path.substring(0, slash);
    if (!folder.startsWith(_withSlash(base))) return null;
    final below = folder.substring(base.length + 1).split('/');
    return below.any((s) => s.isEmpty || s.startsWith('.')) ||
            below.first == 'Library'
        ? null
        : folder;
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

  /// Every folder the shell may be in while [commands] run: [root], plus each
  /// folder a `cd` or `pushd` names. All of them count for every relative
  /// redirect, since a `cd` can fail or run in a subshell. `null` when one is
  /// unclear or is neither in the project nor a scratch folder.
  static Set<String>? _workingDirs(
    List<ShellSimpleCommand> commands, {
    required String? root,
    required String? home,
    required Map<String, String> vars,
  }) {
    if (root == null) return null;
    final dirs = {PermissionPath.slashes(root)};
    for (final c in commands) {
      // `popd` goes back to a folder already listed.
      if (c.name != 'cd' && c.name != 'pushd') continue;
      final arg = _expandVars(
        c.text
            .substring(c.name.length)
            .replaceAll(_quietRedirect, '')
            .replaceAll(RegExp('["\']'), '')
            .trim(),
        vars,
      );
      if (arg.isEmpty || arg.startsWith('-') || arg.contains(RegExp(r'\s'))) {
        return null;
      }
      final next = PermissionPath.isAbsolute(arg) || arg.startsWith('~')
          ? [arg]
          : [for (final d in dirs) '${_withSlash(d)}$arg'];
      for (final dir in next) {
        // Asked of a file in the folder: the same rules as for any target.
        if (!isSafe('${_withSlash(dir)}x', root: root, home: home)) return null;
      }
      dirs.addAll(next);
      if (dirs.length > 64) return null;
    }
    return dirs;
  }

  static final _quietRedirect = RegExp(r'\s*\d*>{1,2}\s*(/dev/null|&\d)');

  static String _withSlash(String p) => p.endsWith('/') ? p : '$p/';
}
