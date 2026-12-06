import 'package:codefusion_host/src/permissions/redirect_policy.dart';
import 'package:codefusion_host/src/permissions/shell_command_parser.dart';
import 'package:core/core.dart';

/// Decides whether saved [PermissionRule]s already answer a tool request, so
/// the user is not asked again. Rules use Claude Code's syntax: `Tool` matches
/// every use of a tool, `Bash(cmd *)` globs the command, file tools glob the
/// path (`*` within one folder, `**` across folders), and
/// `WebFetch(domain:host)` matches a host and its subdomains.
class PermissionRuleMatcher {
  const PermissionRuleMatcher._();

  static const _fileTools = {
    'Read',
    'Edit',
    'Write',
    'MultiEdit',
    'NotebookEdit',
    'Glob',
    'Grep',
  };

  /// Commands that only move around, wait, or test conditions. They run
  /// without a saved rule (a deny rule still refuses them), so
  /// `cd dir && cmd` asks only about `cmd`. `[[` is not here: it evaluates
  /// array subscripts, which can run `$(...)` (the parser marks it opaque).
  static const harmlessCommands = {
    'cd',
    'pushd',
    'popd',
    'true',
    'false',
    'test',
    '[',
    'sleep',
    'wait',
    'break',
    'continue',
    'command', // only `command -v` keeps this name: a lookup
  };

  /// `true` to allow, `false` to deny, `null` when the user must be asked.
  /// Deny wins: a deny rule matching the whole command or any command in it
  /// refuses the request. A Bash command is allowed when its whole text
  /// equals an allow rule, or when [ShellCommandParser] can see every command
  /// it runs (including inside `$(...)`) and each one is harmless or matches
  /// an allow rule. A redirect into a file is fine inside the project at
  /// [root] or under `/tmp` (see [RedirectPolicy]); anywhere else the command
  /// needs an exact rule.
  static bool? evaluate(
    Iterable<PermissionRule> rules,
    String toolName,
    Map<String, Object?> input, {
    String? home,
    String? root,
  }) {
    final allows = rules.where((r) => r.allow).map((r) => r.pattern).toList();
    final denies = rules.where((r) => !r.allow).map((r) => r.pattern);

    if (toolName != 'Bash') {
      if (denies.any(
        (p) => matches(p, toolName, input, home: home, deny: true),
      )) {
        return false;
      }
      if (!_fileTools.contains(toolName)) {
        return allows.any((p) => matches(p, toolName, input, home: home))
            ? true
            : null;
      }
      // Every path the request touches (both ends of a move) must be
      // covered by some allow rule.
      final paths = _paths(input);
      if (paths.isEmpty) {
        return allows.any((p) => _parse(p) == (toolName, null)) ? true : null;
      }
      final allCovered = paths.every(
        (path) => allows.any(
          (p) => _matchesPath(p, toolName, path, home: home, deny: false),
        ),
      );
      return allCovered ? true : null;
    }

    final command = (input['command'] as String?)?.trim() ?? '';
    final parsed = ShellCommandParser.parse(command);
    for (final pattern in denies) {
      if (matchesCommand(pattern, command) ||
          parsed.commands.any(
            (c) =>
                matchesCommand(pattern, c.raw) ||
                (c.text.isNotEmpty && matchesCommand(pattern, c.text)),
          )) {
        return false;
      }
    }
    if (allows.any((p) => _parse(p) == ('Bash', command))) return true;
    if (parsed.opaque || parsed.commands.isEmpty) return null;
    if (!RedirectPolicy.allSafe(parsed.commands, root: root, home: home)) {
      return null;
    }
    final everyCommandAllowed = parsed.commands.every(
      (c) =>
          !c.unsafe &&
          (harmlessCommands.contains(c.name) ||
              allows.any((p) => matchesCommand(p, c.text))),
    );
    return everyCommandAllowed ? true : null;
  }

  /// Input key listing extra paths a file request touches, such as the
  /// destination of an ACP `move`. Every one must match an allow rule.
  static const extraPathsKey = 'file_paths';

  /// Whether [rule] covers one use of [toolName] with [input]. For file
  /// tools an allow rule ([deny] `false`) must cover every path and never
  /// matches a path with a `..` segment; a deny rule ([deny] `true`) matches
  /// when any path, as written or normalized, matches.
  static bool matches(
    String rule,
    String toolName,
    Map<String, Object?> input, {
    String? home,
    bool deny = false,
  }) {
    final (tool, spec) = _parse(rule);
    if (tool != toolName) return false;
    if (spec == null) return true;
    if (toolName == 'Bash') {
      return matchesCommand(rule, (input['command'] as String?)?.trim() ?? '');
    }
    if (_fileTools.contains(toolName)) {
      final paths = _paths(input);
      bool hit(String path) =>
          _matchesPath(rule, toolName, path, home: home, deny: deny);
      if (paths.isEmpty) return false;
      return deny ? paths.any(hit) : paths.every(hit);
    }
    if (toolName == 'WebFetch' && spec.startsWith('domain:')) {
      final host = Uri.tryParse((input['url'] as String?) ?? '')?.host ?? '';
      final domain = spec.substring('domain:'.length);
      return host == domain || host.endsWith('.$domain');
    }
    return false;
  }

  /// Whether the Bash [rule] covers [command]. `cmd *` also matches `cmd`
  /// alone, and the legacy `cmd:*` form means the same as `cmd *`.
  static bool matchesCommand(String rule, String command) {
    final (tool, spec) = _parse(rule);
    if (tool != 'Bash') return false;
    if (spec == null) return true;
    var body = spec;
    var optionalTail = false;
    if (body.endsWith(':*')) {
      body = body.substring(0, body.length - 2);
      optionalTail = true;
    } else if (body.endsWith(' *')) {
      body = body.substring(0, body.length - 2);
      optionalTail = true;
    }
    final pattern = body.split('*').map(RegExp.escape).join('.*');
    final tail = optionalTail ? r'(\s.*)?' : '';
    return RegExp('^$pattern$tail\$', dotAll: true).hasMatch(command);
  }

  /// Every path a file request names: its main path plus [extraPathsKey].
  static List<String> _paths(Map<String, Object?> input) {
    final main = input['file_path'] ?? input['notebook_path'] ?? input['path'];
    final extra = input[extraPathsKey];
    return [
      if (main is String && main.isNotEmpty) main,
      if (extra is List)
        for (final p in extra)
          if (p is String && p.isNotEmpty) p,
    ];
  }

  /// One path against one file rule. `..` segments are resolved by the
  /// filesystem after symlinks, so a path holding one never satisfies an
  /// allow rule; a deny rule is tried on the path as written and normalized.
  static bool _matchesPath(
    String rule,
    String toolName,
    String path, {
    required String? home,
    required bool deny,
  }) {
    final (tool, spec) = _parse(rule);
    if (tool != toolName) return false;
    if (spec == null) return true;
    final glob = _pathGlob(spec, home);
    if (deny) {
      return glob.hasMatch(path) || glob.hasMatch(_normalize(path, home));
    }
    if (path.split('/').contains('..')) return false;
    return glob.hasMatch(path);
  }

  /// Collapses `.`, `..` and repeated slashes (and expands `~/`).
  static String _normalize(String path, String? home) {
    var p = path;
    if (p.startsWith('~/') && home != null) p = '$home${p.substring(1)}';
    final absolute = p.startsWith('/');
    final out = <String>[];
    for (final part in p.split('/')) {
      if (part.isEmpty || part == '.') continue;
      if (part == '..') {
        if (out.isNotEmpty && out.last != '..') {
          out.removeLast();
        } else if (!absolute) {
          out.add('..');
        }
        continue;
      }
      out.add(part);
    }
    final joined = out.join('/');
    return absolute ? '/$joined' : joined;
  }

  static RegExp _pathGlob(String spec, String? home) {
    var glob = spec;
    if (glob.startsWith('~/') && home != null) {
      glob = '$home${glob.substring(1)}';
    }
    final buffer = StringBuffer('^');
    for (var i = 0; i < glob.length; i++) {
      if (glob.startsWith('**', i)) {
        buffer.write('.*');
        i++;
      } else if (glob[i] == '*') {
        buffer.write('[^/]*');
      } else {
        buffer.write(RegExp.escape(glob[i]));
      }
    }
    buffer.write(r'$');
    return RegExp(buffer.toString());
  }

  /// `Tool(spec)` to `(Tool, spec)`; a bare `Tool` has no spec.
  static (String, String?) _parse(String rule) {
    final open = rule.indexOf('(');
    if (open < 0 || !rule.endsWith(')')) return (rule.trim(), null);
    return (rule.substring(0, open), rule.substring(open + 1, rule.length - 1));
  }
}
