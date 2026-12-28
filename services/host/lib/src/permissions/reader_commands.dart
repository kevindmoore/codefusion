import 'package:codefusion_host/src/permissions/permission_rule_matcher.dart';
import 'package:codefusion_host/src/permissions/shell_command_parser.dart';
import 'package:core/core.dart';

/// Text tools that only read and print (`wc`, `cut`, `sort`...). Saying
/// "Always allow" to one of these is not about a project, so once the user
/// allowed it anywhere (any CodeFusion project, or their own
/// `~/.claude/settings.json`) it is not asked about again in the next one.
///
/// Anything that can write a file or start a program stays per project, and
/// so does a reader pointed at keys or credentials.
class ReaderCommands {
  const ReaderCommands._();

  static const programs = {
    'basename', 'cat', 'cmp', 'column', 'comm', 'cut', 'date', 'df', //
    'diff', 'dirname', 'du', 'echo', 'egrep', 'expr', 'fgrep', 'file',
    'grep', 'head', 'id', 'jq', 'ls', 'md5', 'md5sum', 'nl', 'paste',
    'printf', 'ps', 'pwd', 'readlink', 'realpath', 'rg', 'seq', 'sha256sum',
    'shasum', 'sort', 'stat', 'strings', 'tail', 'tr', 'type', 'uname',
    'uniq', 'uptime', 'wc', 'which', 'whoami',
  };

  /// Folders and files that hold keys, and hidden paths spelled with a
  /// wildcard, which could be any of them.
  static final _secret = RegExp(
    r'\.(ssh|aws|gnupg|env|netrc|npmrc|pgpass|kube|docker|azure)\b|'
    r'id_(rsa|dsa|ecdsa|ed25519)|\.(pem|p8|p12|pfx|jks|keystore)\b|'
    r'key\.properties|host_token|credentials|(^|[\s/"=])\.[\w-]*[*?\[{]',
    caseSensitive: false,
  );
  static final _expansion = RegExp(r'[`{]|\$[A-Za-z_{(@*0-9]');

  /// The readers [rules] (from any project) and [userAllows] (the allow list
  /// of the user's own Claude settings) allow with a wildcard, usable for
  /// [command]. Empty when the command mentions a secret, or when one of
  /// [asks] (the user's and the project's ask and deny lists) covers any part
  /// of it.
  static Set<String> allowedFor(
    String command, {
    required Iterable<PermissionRule> rules,
    Iterable<String> userAllows = const [],
    Iterable<String> asks = const [],
  }) {
    if (_secret.hasMatch(command)) return const {};
    final parts = [
      command,
      for (final c in ShellCommandParser.parse(command).commands) ...[
        c.raw,
        if (c.text.isNotEmpty) c.text,
      ],
    ];
    if (asks.any(
      (rule) => parts.any((p) => PermissionRuleMatcher.matchesCommand(rule, p)),
    )) {
      return const {};
    }
    final patterns = {
      for (final r in rules)
        if (r.allow) r.pattern,
      ...userAllows,
    };
    return {
      for (final p in programs)
        if (patterns.contains('Bash($p *)') || patterns.contains('Bash($p:*)'))
          p,
    };
  }

  /// Whether [command] only reads: some of these programs have an option
  /// that writes a file (`sort -o`), runs a program (`rg --pre`) or sets a
  /// variable (`printf -v`).
  static bool onlyReads(ShellSimpleCommand command) {
    if (command.unsafe || !programs.contains(command.name)) return false;
    final text = command.text.replaceAll(RegExp(r'''["'\\]'''), '');
    final args = text.trim().split(RegExp(r'\s+')).skip(1).toList();
    bool shortFlag(String letter) => args.any(
      (a) => a.startsWith('-') && !a.startsWith('--') && a.contains(letter),
    );
    return switch (command.name) {
      'rg' => !text.contains('--pre') && !text.contains('--hostname-bin'),
      'sort' =>
        !_expansion.hasMatch(text) &&
            !shortFlag('o') &&
            !args.any((a) => a.startsWith('--o') || a.startsWith('--c')),
      // `uniq in out` writes `out`.
      'uniq' =>
        !_expansion.hasMatch(text) &&
            args.where((a) => !a.startsWith('-')).length <= 1,
      'printf' => args.isEmpty || !args.first.startsWith('-'),
      'file' =>
        !_expansion.hasMatch(text) &&
            !shortFlag('C') &&
            !args.any((a) => a.startsWith('--c')),
      _ => true,
    };
  }
}
