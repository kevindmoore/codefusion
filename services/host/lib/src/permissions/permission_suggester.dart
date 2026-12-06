import 'package:codefusion_host/src/permissions/permission_rule_matcher.dart';
import 'package:codefusion_host/src/permissions/shell_command_extractor.dart';
import 'package:core/core.dart';

/// The rules a permission prompt offers to remember: one for exactly this
/// request, one broader rule, and (for compound shell commands) one rule per
/// command so the user can toggle individual commands on/off.
typedef PermissionSuggestion = ({
  String exact,
  String broad,
  List<String> segmentRules,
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
  }) {
    if (toolName == 'Bash') {
      final command = (input['command'] as String?)?.trim() ?? '';
      if (command.isEmpty) {
        return (exact: 'Bash', broad: 'Bash', segmentRules: const ['Bash']);
      }
      final extracted = ShellCommandExtractor.extract(command);
      final segmentRules = <String>[];
      String? matchedOverridable;
      for (final entry in extracted) {
        final over = _matchingOverridable(overridableRules, entry.segment);
        final exactOnly = ShellCommandExtractor.exactOnlyCommands.contains(
          entry.command,
        );
        final rule =
            over ??
            (exactOnly ? 'Bash(${entry.segment})' : 'Bash(${entry.command} *)');
        matchedOverridable ??= over;
        if (!segmentRules.contains(rule)) {
          segmentRules.add(rule);
        }
      }
      if (segmentRules.isEmpty) {
        // Nothing nameable (only `cd`, a redirect, `$VAR`...): remember
        // exactly this command rather than every Bash command.
        segmentRules.add('Bash($command)');
      }
      matchedOverridable ??= _matchingOverridable(overridableRules, command);
      final broad =
          matchedOverridable ?? _pickDefaultBroad(segmentRules, savedRules);
      return (
        exact: 'Bash($command)',
        broad: broad,
        segmentRules: segmentRules,
      );
    }
    if (_fileTools.contains(toolName) || toolName == 'NotebookEdit') {
      final path =
          (input['file_path'] ?? input['notebook_path']) as String? ?? '';
      if (path.isEmpty) {
        return (exact: toolName, broad: toolName, segmentRules: [toolName]);
      }
      final slash = path.lastIndexOf('/');
      final dir = slash > 0 ? path.substring(0, slash) : path;
      final broad = '$toolName($dir/**)';
      return (exact: '$toolName($path)', broad: broad, segmentRules: [broad]);
    }
    if (toolName == 'WebFetch') {
      final host = Uri.tryParse((input['url'] as String?) ?? '')?.host ?? '';
      if (host.isEmpty) {
        return (exact: toolName, broad: toolName, segmentRules: [toolName]);
      }
      final rule = 'WebFetch(domain:$host)';
      return (exact: rule, broad: rule, segmentRules: [rule]);
    }
    return (exact: toolName, broad: toolName, segmentRules: [toolName]);
  }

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
