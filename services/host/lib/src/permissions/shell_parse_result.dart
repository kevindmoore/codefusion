import 'package:codefusion_host/src/permissions/shell_simple_command.dart';

/// The commands a shell script runs.
class ShellParseResult {
  const ShellParseResult(this.commands, {required this.opaque});

  /// Every simple command, including those inside `$(...)`, backticks and
  /// `<(...)`, in the order they finish.
  final List<ShellSimpleCommand> commands;

  /// The script uses syntax this parser does not fully model (an
  /// unterminated quote, `case` arms, `$'...'`, arithmetic, `[[ ]]`, function
  /// definitions, substitutions inside an unquoted heredoc body...), so it
  /// may run something not listed in [commands]. Such a script is never
  /// approved by a wildcard rule.
  final bool opaque;
}
