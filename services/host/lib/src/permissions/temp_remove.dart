import 'package:codefusion_host/src/permissions/redirect_policy.dart';
import 'package:codefusion_host/src/permissions/shell_command_parser.dart';
import 'package:codefusion_host/src/permissions/symlink_resolver.dart';
import 'package:core/core.dart';

/// Recognizes an `rm` that can only delete temporary files, such as
/// `rm -rf /tmp/build-test`. It is the one `rm` that runs without asking.
///
/// Every path must be written out in full below `/tmp`. Anything less certain
/// still asks: a variable, a relative path, `..`, `/tmp` or `/tmp/*` itself,
/// a symlink that leads elsewhere, or the project's own folder when the
/// project lives in `/tmp`.
class TempRemove {
  const TempRemove._();

  static final _flag = RegExp(
    r'^(-[rRfvdiI]+|--recursive|--force|--verbose|--)$',
  );

  /// A plain path, quoted or not, with no character the shell expands
  /// except `*`.
  static final _path = RegExp(r'''^(["']?)(/[A-Za-z0-9_./*+=:@%,-]+)\1$''');

  static final _quietRedirect = RegExp(
    r'\s+(\d*|&)>{1,2}\s*(/dev/null|&\d)(?=\s|$)',
  );

  /// The commands in one script that only delete temporary files. None do
  /// when the script also makes links, which could redirect a path.
  static Set<ShellSimpleCommand> among(
    List<ShellSimpleCommand> commands, {
    required String? root,
  }) {
    if (root == null || commands.any((c) => c.name == 'ln')) return const {};
    return {
      for (final c in commands)
        if (_onlyTemp(c, root)) c,
    };
  }

  /// Whether [command] runs an `rm -rf` on anything but temporary files, as
  /// far as can be told. Danger mode still asks about these.
  static bool forcedElsewhere(String command, {required String root}) {
    if (!isForcedRecursiveRemove(command)) return false;
    final parsed = ShellCommandParser.parse(command);
    if (parsed.opaque) return true;
    return isForcedRecursiveRemove(
      without(command, among(parsed.commands, root: root)),
    );
  }

  /// [command] with the [harmless] commands taken out. Everything else is
  /// left, including text that is not a command here (a heredoc handed to
  /// `bash`).
  static String without(String command, Set<ShellSimpleCommand> harmless) {
    var rest = command;
    for (final c in harmless) {
      rest = rest.replaceAll(
        RegExp('${RegExp.escape(c.raw.trim())}(?=[ \\t]*(\$|[;&|\\n)`]))'),
        'true',
      );
    }
    return rest;
  }

  static bool _onlyTemp(ShellSimpleCommand c, String root) {
    if (c.name != 'rm' || c.unsafe || c.variables.isNotEmpty) return false;
    final words = c.text
        .replaceAll(_quietRedirect, '')
        .trim()
        .split(RegExp(r'\s+'))
        .skip(1);
    var paths = 0;
    for (final word in words) {
      if (_flag.hasMatch(word)) continue;
      final path = _path.firstMatch(word)?.group(2);
      if (path == null || !_isTemp(path, root)) return false;
      paths++;
    }
    return paths > 0;
  }

  static bool _isTemp(String path, String root) {
    var place = path;
    if (path.contains('*')) {
      // Only in the last part, and below a folder of its own. `.*` can match
      // `..`.
      final slash = path.lastIndexOf('/');
      place = path.substring(0, slash);
      if (place.contains('*') || path.startsWith('.', slash + 1)) return false;
    }
    if (!RedirectPolicy.isSafe(place, root: null)) return false;
    final real = SymlinkResolver.resolve(place)?.toLowerCase();
    final project = SymlinkResolver.resolve(root)?.toLowerCase();
    return real != null &&
        project != null &&
        real != project &&
        !real.startsWith('$project/') &&
        !project.startsWith('$real/');
  }
}
