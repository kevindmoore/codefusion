import 'package:codefusion_host/src/permissions/permission_rule_matcher.dart';
import 'package:codefusion_host/src/permissions/shell_command_parser.dart';

/// Lists the programs a Bash script runs, for permission rule suggestions.
/// Uses the same [ShellCommandParser] as [PermissionRuleMatcher], so a rule
/// saved from a suggestion is exactly what the matcher checks next time.
class ShellCommandExtractor {
  const ShellCommandExtractor._();

  /// Programs that delete, move, change ownership or take over things. A
  /// prompt never offers to allow every use of these (`rm *`); it offers
  /// only the exact command, so each new use is asked about again.
  static const exactOnlyCommands = {
    'rm', 'rmdir', 'mv', 'chmod', 'chown', 'sudo', 'kill', 'killall', //
    'pkill', 'dd', 'shred', 'truncate',
  };

  /// Deduplicated `(command, segment)` pairs in the order they run. Programs
  /// in [PermissionRuleMatcher.harmlessCommands] (such as `cd`) need no rule
  /// and are left out, as are commands with no identifiable program.
  /// [exactOnlyCommands] are deduplicated by their full text, so two
  /// different `rm` commands are listed separately.
  static List<({String command, String segment})> extract(String script) {
    final results = <({String command, String segment})>[];
    final seen = <String>{};
    for (final c in ShellCommandParser.parse(script).commands) {
      if (c.name.isEmpty) continue;
      if (PermissionRuleMatcher.harmlessCommands.contains(c.name)) continue;
      final key = exactOnlyCommands.contains(c.name) ? c.text : c.name;
      if (seen.add(key)) {
        results.add((command: c.name, segment: c.text));
      }
    }
    return results;
  }
}
