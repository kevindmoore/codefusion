/// One simple command found in a shell script.
class ShellSimpleCommand {
  const ShellSimpleCommand({
    required this.raw,
    required this.text,
    required this.name,
    required this.unsafe,
    this.redirects = const [],
  });

  /// The segment as written, e.g. `(FOO=1 time dart test 2>&1`.
  final String raw;

  /// The command from its executable onward, with grouping parens, shell
  /// keywords (`if`, `do`, `then`...), wrappers (`time`, `nohup`, `env`...)
  /// and harmless `VAR=value` prefixes removed, e.g. `dart test 2>&1`.
  final String text;

  /// The executable, e.g. `dart`. Empty when it could not be identified.
  final String name;

  /// Sets a variable that is not known to be harmless (`PATH`,
  /// `GIT_EXTERNAL_DIFF`...) or has no identifiable executable. A wildcard
  /// rule never approves it.
  final bool unsafe;

  /// Files it writes or reads through a redirection (`> out.txt`,
  /// `< in.txt`, `>&file`), as written. `/dev/null` and descriptors are left
  /// out. A wildcard rule approves the command only when every one is a safe
  /// place.
  final List<String> redirects;
}
