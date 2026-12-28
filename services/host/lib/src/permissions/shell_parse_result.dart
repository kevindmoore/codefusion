import 'package:codefusion_host/src/permissions/shell_simple_command.dart';
import 'package:codefusion_host/src/permissions/shell_variables.dart';

/// The commands a shell script runs.
class ShellParseResult {
  const ShellParseResult(
    this.commands, {
    required this.opaque,
    this.assignments = const {},
    this.variables,
  });

  /// Every simple command, including those inside `$(...)`, backticks and
  /// `<(...)`, in the order they finish.
  final List<ShellSimpleCommand> commands;

  /// The script uses syntax this parser does not fully model (an
  /// unterminated quote, `case` arms, `$'...'`, arithmetic, `[[ ]]`, function
  /// definitions, substitutions inside an unquoted heredoc body...), so it
  /// may run something not listed in [commands]. Such a script is never
  /// approved by a wildcard rule.
  final bool opaque;

  /// Unambiguous single-assignment local variables (`B=$PWD/build/out`),
  /// used by `RedirectPolicy` to resolve paths like `> $B/test.log`.
  /// Variables set anywhere else too (a loop, `read`...) or with
  /// dynamic/unsafe values are omitted so resolution always fails closed.
  final Map<String, String> assignments;

  /// What the script's variables can hold; `null` when not known.
  final ShellVariables? variables;
}
