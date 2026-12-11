import 'package:codefusion_host/src/permissions/permission_path.dart';
import 'package:codefusion_host/src/permissions/permission_rule_matcher.dart';
import 'package:codefusion_host/src/permissions/redirect_policy.dart';
import 'package:codefusion_host/src/permissions/shell_command_extractor.dart';
import 'package:codefusion_host/src/permissions/shell_command_parser.dart';
import 'package:core/core.dart';

/// The rules a permission prompt offers to remember: one for exactly this
/// request, one broader rule, and (for compound shell commands) one rule per
/// command so the user can toggle individual commands on/off.
///
/// [alreadyAllowed] names the programs in the command that saved rules
/// already allow (`git`, `tail`). They are not offered again; the prompt
/// lists them so it is clear what is new.
typedef PermissionSuggestion = ({
  String exact,
  String broad,
  List<String> segmentRules,
  List<String> alreadyAllowed,
});

/// Builds the "Always allow / Always deny" choices for a permission prompt.
class PermissionSuggester {
  const PermissionSuggester._();

  static const _fileTools = {'Read', 'Edit', 'Write', 'MultiEdit'};
  static const _shellBoilerplate = {'cd', 'pushd', 'popd', 'export', 'unset'};

  /// For Bash, extracts one rule per actual command (ignoring parameters,
  /// heredoc bodies, quoted separators, and shell keywords). If a segment hits
  /// a provider deny rule in [overridableRules], that rule is used so allowing
  /// it covers every command the deny rule would have blocked.
  static PermissionSuggestion suggest(
    String toolName,
    Map<String, Object?> input, {
    Iterable<String> overridableRules = const [],
    Iterable<PermissionRule> savedRules = const [],
    String? home,
    String? root,
  }) {
    if (toolName == 'Bash') {
      final command = (input['command'] as String?)?.trim() ?? '';
      if (command.isEmpty) {
        return _single('Bash');
      }
      final parsed = ShellCommandParser.parse(command);
      final allows = [
        for (final r in savedRules)
          if (r.allow) r.pattern,
      ];
      // Per-segment rules can never approve an opaque script or a redirect
      // outside the project / `/tmp`. Offer the exact whole command then.
      final needsWholeExact =
          parsed.opaque ||
          parsed.commands.isEmpty ||
          !RedirectPolicy.allSafe(
            parsed.commands,
            root: root,
            home: home,
            assignments: parsed.assignments,
          );
      if (needsWholeExact) {
        final alreadyAllowed = <String>[];
        for (final c in parsed.commands) {
          if (c.name.isEmpty ||
              c.unsafe ||
              PermissionRuleMatcher.harmlessCommands.contains(c.name)) {
            continue;
          }
          if (allows.any(
                (p) => PermissionRuleMatcher.allowsCommand(p, c.text),
              ) &&
              !alreadyAllowed.contains(c.name)) {
            alreadyAllowed.add(c.name);
          }
        }
        final over = _matchingOverridable(overridableRules, command);
        final rule = over ?? 'Bash($command)';
        return (
          exact: 'Bash($command)',
          broad: rule,
          segmentRules: [rule],
          alreadyAllowed: alreadyAllowed,
        );
      }
      final segmentRules = <String>[];
      final alreadyAllowed = <String>[];
      String? matchedOverridable;
      for (final c in parsed.commands) {
        if (c.unsafe) {
          if (c.raw.isEmpty) continue;
          if (allows.any(
            (p) => PermissionRuleMatcher.matchesExactCommand(p, c.raw),
          )) {
            final label = c.name.isNotEmpty ? c.name : c.raw;
            if (!alreadyAllowed.contains(label)) {
              alreadyAllowed.add(label);
            }
            continue;
          }
          final over = _matchingOverridable(overridableRules, c.raw);
          final rule = over ?? 'Bash(${c.raw})';
          matchedOverridable ??= over;
          if (!segmentRules.contains(rule)) {
            segmentRules.add(rule);
          }
          continue;
        }
        if (c.name.isEmpty) continue;
        if (PermissionRuleMatcher.harmlessCommands.contains(c.name)) continue;
        // Already approved: nothing to decide about this part.
        if (allows.any((p) => PermissionRuleMatcher.allowsCommand(p, c.text))) {
          if (!alreadyAllowed.contains(c.name)) {
            alreadyAllowed.add(c.name);
          }
          continue;
        }
        final over = _matchingOverridable(overridableRules, c.text);
        final exactOnly = ShellCommandExtractor.exactOnlyCommands.contains(
          c.name,
        );
        final rule =
            over ?? (exactOnly ? 'Bash(${c.text})' : 'Bash(${c.name} *)');
        matchedOverridable ??= over;
        if (!segmentRules.contains(rule)) {
          segmentRules.add(rule);
        }
      }
      if (segmentRules.isEmpty) {
        // Every program is allowed (or none is nameable), yet the command
        // still asked: it writes outside the project, or uses syntax that
        // cannot be checked. Only this exact command can be remembered.
        segmentRules.add('Bash($command)');
      }
      matchedOverridable ??= _matchingOverridable(overridableRules, command);
      final broad =
          matchedOverridable ?? _pickDefaultBroad(segmentRules, savedRules);
      return (
        exact: 'Bash($command)',
        broad: broad,
        segmentRules: segmentRules,
        alreadyAllowed: alreadyAllowed,
      );
    }
    if (_fileTools.contains(toolName) || toolName == 'NotebookEdit') {
      final path = PermissionPath.slashes(
        (input['file_path'] ?? input['notebook_path']) as String? ?? '',
      );
      if (path.isEmpty) return _single(toolName);
      final slash = path.lastIndexOf('/');
      final dir = slash > 0 ? path.substring(0, slash) : path;
      final broad = '$toolName($dir/**)';
      return (
        exact: '$toolName($path)',
        broad: broad,
        segmentRules: [broad],
        alreadyAllowed: const [],
      );
    }
    if (toolName == 'WebFetch') {
      final host = Uri.tryParse((input['url'] as String?) ?? '')?.host ?? '';
      if (host.isEmpty) return _single(toolName);
      return _single('WebFetch(domain:$host)');
    }
    return _single(toolName);
  }

  static PermissionSuggestion _single(String rule) => (
    exact: rule,
    broad: rule,
    segmentRules: [rule],
    alreadyAllowed: const [],
  );

  static String? _matchingOverridable(
    Iterable<String> overridableRules,
    String command,
  ) {
    for (final rule in overridableRules) {
      if (PermissionRuleMatcher.matchesCommand(rule, command)) {
        return rule;
      }
    }
    return null;
  }

  static String _pickDefaultBroad(
    List<String> segmentRules,
    Iterable<PermissionRule> savedRules,
  ) {
    final savedAllows = savedRules
        .where((r) => r.allow)
        .map((r) => r.pattern)
        .toSet();
    bool isBoilerplate(String rule) {
      final prog = _programName(rule);
      return _shellBoilerplate.contains(prog);
    }

    for (final rule in segmentRules) {
      if (!isBoilerplate(rule) && !savedAllows.contains(rule)) return rule;
    }
    for (final rule in segmentRules) {
      if (!isBoilerplate(rule)) return rule;
    }
    return segmentRules.first;
  }

  static String _programName(String rule) {
    if (!rule.startsWith('Bash(') || !rule.endsWith(')')) return '';
    return rule.substring(5, rule.length - 1).split(RegExp(r'\s+')).first;
  }
}
