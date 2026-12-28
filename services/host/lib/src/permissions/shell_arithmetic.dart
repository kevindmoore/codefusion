import 'package:codefusion_host/src/permissions/shell_simple_command.dart';
import 'package:codefusion_host/src/permissions/shell_variables.dart';

/// Decides whether the `$((...))` in a script can only do sums.
///
/// The shell evaluates a variable's value inside arithmetic, so with
/// `i='a[$(cmd)]'`, `$((i+1))` runs `cmd`. A counter (`i=0; i=$((i+1))`)
/// is fine: everything the script ever puts in `i` is a number.
class ShellArithmetic {
  const ShellArithmetic._();

  /// Numbers, operators, `name` and `$name`. No subscript, quote, brace or
  /// nested `$(...)`.
  static final _sum = RegExp(
    r'^(?:[A-Za-z0-9_\s+\-*/%()<>=!&|^~?:,]|\$(?=[A-Za-z_]))*$',
  );
  static final _name = RegExp(r'(?<![A-Za-z0-9_])[A-Za-z_][A-Za-z0-9_]*');

  /// Whether every one of [bodies] (the text inside each `$((...))` of
  /// [script]) is plain sums over numbers and variables that only ever hold
  /// numbers. [commands] are all the commands the script runs.
  static bool onlySums(
    String script,
    Iterable<String> bodies,
    Iterable<ShellSimpleCommand> commands,
  ) {
    if (!bodies.every(_sum.hasMatch)) return false;
    final names = {
      for (final body in bodies)
        for (final m in _name.allMatches(body)) m[0]!,
    };
    if (names.isEmpty) return true;
    if (commands.any(ShellVariables.mightSet)) return false;
    final text = ShellVariables.joinLines(script);
    return names.every((name) => ShellVariables.onlyNumbers(name, text));
  }
}
