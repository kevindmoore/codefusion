import 'package:codefusion_host/src/permissions/permission_path.dart';
import 'package:codefusion_host/src/permissions/reader_commands.dart';
import 'package:codefusion_host/src/permissions/redirect_policy.dart';
import 'package:codefusion_host/src/permissions/shell_command_parser.dart';
import 'package:codefusion_host/src/permissions/symlink_resolver.dart';
import 'package:codefusion_host/src/permissions/temp_remove.dart';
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
    'exit',
    ':',
    'command', // only `command -v` keeps this name: a lookup
  };

  /// Programs that delete, change ownership or take over things. An
  /// allow rule for one of these covers only its exact text: `Bash(rm -f *)`
  /// allows the literal `rm -f *`, never `rm -f ~/.zshrc`. (Deny rules still
  /// use `*` as a wildcard.) An `rm` of temporary files needs no rule: see
  /// [TempRemove].
  static const exactOnlyCommands = {
    'rm', 'rmdir', 'chown', 'sudo', 'killall', //
    'pkill', 'dd', 'shred', 'truncate',
  };

  /// Whether [rule] is an exact `Bash(<command>)` rule for [command] (no
  /// wildcard expansion). Used for `unsafe` segments like `export PATH=...`
  /// so approving one specific export never approves arbitrary exports.
  static bool matchesExactCommand(String rule, String command) =>
      command.isNotEmpty && _parse(rule) == ('Bash', command);

  /// Whether the allow [rule] covers [command]. Like [matchesCommand], but
  /// rules for [exactOnlyCommands] must equal the command exactly.
  static bool allowsCommand(String rule, String command) {
    final (tool, spec) = _parse(rule);
    if (tool == 'Bash' && spec != null) {
      final program = spec.trimLeft().split(RegExp(r'\s+')).first;
      if (exactOnlyCommands.contains(program)) return spec == command;
    }
    return matchesCommand(rule, command);
  }

  /// `[` and `test` run nothing themselves, but `-v 'a[$(cmd)]'` (and
  /// numeric tests in some shells) evaluate an array subscript, which can
  /// run a command. Any `[` or `]` in their arguments needs a rule.
  static bool _harmless(ShellSimpleCommand c) {
    if (!harmlessCommands.contains(c.name)) return false;
    if (c.name != '[' && c.name != 'test') return true;
    var args = c.text.trim().substring(c.name.length);
    if (c.name == '[' && args.trimRight().endsWith(']')) {
      args = args.trimRight();
      args = args.substring(0, args.length - 1);
    }
    return !args.contains('[') && !args.contains(']');
  }

  /// `true` to allow, `false` to deny, `null` when the user must be asked.
  /// Deny wins: a deny rule matching the whole command or any command in it
  /// refuses the request. A Bash command is allowed when its whole text
  /// equals an allow rule, or when [ShellCommandParser] can see every command
  /// it runs (including inside `$(...)`) and each one is harmless or matches
  /// an allow rule. A redirect into a file is fine inside the project at
  /// [root] or under `/tmp` (see [RedirectPolicy]); anywhere else the command
  /// needs an exact rule. [readers] are the read-only programs allowed
  /// without a rule here (see [ReaderCommands.allowedFor]).
  static bool? evaluate(
    Iterable<PermissionRule> rules,
    String toolName,
    Map<String, Object?> input, {
    String? home,
    String? root,
    Set<String> readers = const {},
  }) {
    final allows = rules.where((r) => r.allow).map((r) => r.pattern).toList();
    final denies = rules.where((r) => !r.allow).map((r) => r.pattern);

    if (toolName != 'Bash') {
      if (denies.any(
        (p) => matches(p, toolName, input, home: home, deny: true, root: root),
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
          (p) => _matchesPath(
            p,
            toolName,
            path,
            home: home,
            deny: false,
            root: root,
          ),
        ),
      );
      return allCovered ? true : null;
    }

    final command = (input['command'] as String?)?.trim() ?? '';
    final parsed = ShellCommandParser.parse(command);
    final tempRemoves = parsed.opaque
        ? const <ShellSimpleCommand>{}
        : TempRemove.among(parsed.commands, root: root);
    for (final pattern in denies) {
      // This one is about the disk, not `/tmp`. Any other rule against `rm`
      // still refuses temporary files too.
      final exempt = pattern == removeBelowRootRule
          ? tempRemoves
          : const <ShellSimpleCommand>{};
      if (matchesCommand(pattern, TempRemove.without(command, exempt)) ||
          parsed.commands.any(
            (c) =>
                !exempt.contains(c) &&
                (matchesCommand(pattern, c.raw) ||
                    (c.text.isNotEmpty && matchesCommand(pattern, c.text))),
          )) {
        return false;
      }
    }
    if (allows.any((p) => _parse(p) == ('Bash', command))) return true;
    if (parsed.opaque || parsed.commands.isEmpty) return null;
    final outside = RedirectPolicy.unsafeTargets(
      parsed.commands,
      root: root,
      home: home,
      assignments: parsed.assignments,
      variables: parsed.variables,
    );
    if (!outside.every((t) => allowsWrite(rules, t, home: home))) return null;
    final everyCommandAllowed = parsed.commands.every(
      (c) =>
          tempRemoves.contains(c) ||
          (c.variables.every((v) => allowsVariable(allows, v, c)) &&
              allowsProgram(allows, c, readers: readers)),
    );
    return everyCommandAllowed ? true : null;
  }

  /// Whether the user's file rules let a redirect touch [target], a path
  /// outside the project: some `Edit(folder/**)` allows it and none denies.
  static bool allowsWrite(
    Iterable<PermissionRule> rules,
    String target, {
    String? home,
  }) {
    final path = _expandHome(target, home);
    if (!PermissionPath.isAbsolute(path) ||
        RegExp(r'[$`*?\[\]{}\\]').hasMatch(path)) {
      return false;
    }
    bool hit(PermissionRule r) =>
        _matchesPath(r.pattern, 'Edit', path, home: home, deny: !r.allow);
    return rules.any((r) => r.allow && hit(r)) &&
        !rules.any((r) => !r.allow && hit(r));
  }

  /// Whether setting [variable] in [c] is allowed: `Bash(PATH=*)` covers any
  /// value; an older rule may name the whole text.
  static bool allowsVariable(
    Iterable<String> allows,
    String variable,
    ShellSimpleCommand c,
  ) => allows.any(
    (p) => p == 'Bash($variable=*)' || matchesExactCommand(p, c.raw),
  );

  /// Whether the program [c] runs is allowed, its variables aside.
  static bool allowsProgram(
    Iterable<String> allows,
    ShellSimpleCommand c, {
    Set<String> readers = const {},
  }) {
    if (allows.any((p) => matchesExactCommand(p, c.raw))) return true;
    if (c.unsafe) return false;
    if (c.name.isEmpty) return c.variables.isNotEmpty;
    // `export X=1` does nothing but set the variables checked by name.
    if (c.name == 'export' && !c.text.contains(' -')) return true;
    return _harmless(c) ||
        (readers.contains(c.name) && ReaderCommands.onlyReads(c)) ||
        allows.any((p) => allowsCommand(p, c.text));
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
    String? root,
  }) {
    final (tool, spec) = _parse(rule);
    if (tool != toolName) return false;
    if (spec == null) return true;
    if (toolName == 'Bash') {
      return matchesCommand(rule, (input['command'] as String?)?.trim() ?? '');
    }
    if (_fileTools.contains(toolName)) {
      final paths = _paths(input);
      bool hit(String path) => _matchesPath(
        rule,
        toolName,
        path,
        home: home,
        deny: deny,
        root: root,
      );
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
  /// allow rule. An allow rule must also match where the path really leads
  /// once symlinks are followed ([SymlinkResolver]): `Edit(/proj/**)` does
  /// not cover `/proj/keys/id_rsa` when `/proj/keys` links to `~/.ssh`. A
  /// deny rule matches the path as written, normalized, or resolved.
  ///
  /// A relative path (and a relative rule) is taken against the project at
  /// [root]; without a [root] it is matched as written.
  static bool _matchesPath(
    String rule,
    String toolName,
    String path, {
    required String? home,
    required bool deny,
    String? root,
  }) {
    final (tool, rawSpec) = _parse(rule);
    if (tool != toolName) return false;
    if (rawSpec == null) return true;
    final spec = PermissionPath.slashes(rawSpec);
    path = PermissionPath.slashes(path);
    home = home == null ? null : PermissionPath.slashes(home);
    root = root == null ? null : PermissionPath.slashes(root);
    final glob = _pathGlob(spec, home);
    if (deny) {
      if (glob.hasMatch(path) || glob.hasMatch(_normalize(path, home))) {
        return true;
      }
    } else {
      if (path.split('/').contains('..')) return false;
      if (!glob.hasMatch(path)) return false;
    }
    var absolutePath = _expandHome(path, home);
    var absoluteSpec = _expandHome(spec, home);
    if (!PermissionPath.isAbsolute(absolutePath)) {
      if (root == null) return !deny;
      absolutePath = '${_withSlash(root)}$absolutePath';
      if (!PermissionPath.isAbsolute(absoluteSpec)) {
        absoluteSpec = '${_withSlash(root)}$absoluteSpec';
      }
    }
    final resolved = SymlinkResolver.resolve(_normalize(absolutePath, home));
    if (resolved == null) return false; // Unknown: allow fails closed.
    return _pathGlob(absoluteSpec, home).hasMatch(resolved) ||
        _resolvedGlob(absoluteSpec).hasMatch(resolved);
  }

  /// [spec] with the folder before its first wildcard (or, for a plain
  /// path, its parent folder) replaced by where that folder really is, so
  /// a rule for `/tmp/**` still covers files under `/private/tmp`.
  static RegExp _resolvedGlob(String spec) {
    final segments = spec.split('/');
    var literal = segments.indexWhere((s) => s.contains('*'));
    if (literal < 0) literal = segments.length - 1;
    final prefix = segments.take(literal).join('/');
    final resolved = prefix.isEmpty ? null : SymlinkResolver.resolve(prefix);
    if (resolved == null) return _pathGlob(spec, null);
    final rest = segments.skip(literal).join('/');
    return _pathGlob('${_withSlash(resolved)}$rest', null);
  }

  static String _expandHome(String path, String? home) =>
      path.startsWith('~/') && home != null
      ? '$home${path.substring(1)}'
      : path;

  static String _withSlash(String p) => p.endsWith('/') ? p : '$p/';

  /// Collapses `.`, `..` and repeated slashes (and expands `~/`).
  static String _normalize(String path, String? home) {
    var p = path;
    if (p.startsWith('~/') && home != null) p = '$home${p.substring(1)}';
    // A drive (`C:`) is the root on Windows: `..` never climbs above it.
    final drive = PermissionPath.drive(p);
    if (drive.isNotEmpty) p = p.substring(drive.length);
    final absolute = drive.isNotEmpty || p.startsWith('/');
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
    return absolute ? '$drive/$joined' : joined;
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
    // Windows file names ignore case, so a deny rule for `C:/Users/me/.ssh`
    // must also catch `c:/users/me/.ssh`.
    return RegExp(
      buffer.toString(),
      caseSensitive: !PermissionPath.caseInsensitive,
    );
  }

  /// `Tool(spec)` to `(Tool, spec)`; a bare `Tool` has no spec.
  static (String, String?) _parse(String rule) {
    final open = rule.indexOf('(');
    if (open < 0 || !rule.endsWith(')')) return (rule.trim(), null);
    return (rule.substring(0, open), rule.substring(open + 1, rule.length - 1));
  }
}
