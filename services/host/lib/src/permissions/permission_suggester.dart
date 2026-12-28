import 'package:codefusion_host/src/permissions/permission_path.dart';
import 'package:codefusion_host/src/permissions/permission_rule_matcher.dart';
import 'package:codefusion_host/src/permissions/reader_commands.dart';
import 'package:codefusion_host/src/permissions/redirect_policy.dart';
import 'package:codefusion_host/src/permissions/shell_command_extractor.dart';
import 'package:codefusion_host/src/permissions/shell_command_parser.dart';
import 'package:codefusion_host/src/permissions/temp_remove.dart';
import 'package:core/core.dart';

/// The rules a permission prompt offers to remember: one broader rule, and
/// for shell commands one per program, variable or folder that is new, so the
/// user can toggle them. [exact] is only for denying exactly this request.
///
/// [alreadyAllowed] names the programs in the command that saved rules
/// already allow (`git`, `tail`). They are not offered again; the prompt
/// lists them so it is clear what is new.
///
/// A shell rule is never one exact command line, which would hardly ever
/// match again. [note] says what will ask again whatever is saved, and why.
typedef PermissionSuggestion = ({
  String exact,
  String broad,
  List<String> segmentRules,
  List<String> alreadyAllowed,
  String? note,
});

/// Builds the "Always allow / Always deny" choices for a permission prompt.
class PermissionSuggester {
  const PermissionSuggester._();

  static const _fileTools = {'Read', 'Edit', 'Write', 'MultiEdit'};
  static const _shellBoilerplate = {'cd', 'pushd', 'popd', 'export', 'unset'};

  /// For Bash, extracts one rule per actual command (ignoring parameters,
  /// heredoc bodies, quoted separators, and shell keywords). If a segment hits
  /// a provider deny rule in [overridableRules], that rule is used so allowing
  /// it covers every command the deny rule would have blocked. [readers]
  /// need no rule here (see [ReaderCommands.allowedFor]).
  static PermissionSuggestion suggest(
    String toolName,
    Map<String, Object?> input, {
    Iterable<String> overridableRules = const [],
    Iterable<PermissionRule> savedRules = const [],
    String? home,
    String? root,
    Set<String> readers = const {},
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
      final segmentRules = <String>[];
      final alreadyAllowed = <String>[];
      final notes = <String>[];
      String? matchedOverridable;
      void offer(String rule) {
        if (!segmentRules.contains(rule)) segmentRules.add(rule);
      }

      final outside =
          RedirectPolicy.unsafeTargets(
            parsed.commands,
            root: root,
            home: home,
            assignments: parsed.assignments,
            variables: parsed.variables,
          ).where(
            (t) =>
                !PermissionRuleMatcher.allowsWrite(savedRules, t, home: home),
          );
      for (final target in outside) {
        final folder = RedirectPolicy.folderToOffer(target, home);
        if (folder != null) {
          offer('Edit($folder/**)');
        } else {
          notes.add('it uses $target, outside the project');
        }
      }
      if (parsed.opaque || parsed.commands.isEmpty) {
        notes.add('it has shell syntax CodeFusion cannot check');
      }
      final tempRemoves = TempRemove.among(parsed.commands, root: root);
      for (final c in parsed.commands) {
        if (tempRemoves.contains(c)) continue;
        for (final v in c.variables) {
          if (!PermissionRuleMatcher.allowsVariable(allows, v, c)) {
            offer('Bash($v=*)');
          }
        }
        if (PermissionRuleMatcher.allowsProgram(allows, c, readers: readers)) {
          final builtin =
              c.name.isEmpty ||
              c.name == 'export' ||
              PermissionRuleMatcher.harmlessCommands.contains(c.name);
          if (!builtin && !alreadyAllowed.contains(c.name)) {
            alreadyAllowed.add(c.name);
          }
          continue;
        }
        final over = _matchingOverridable(overridableRules, c.text);
        matchedOverridable ??= over;
        if (over != null) {
          offer(over);
        } else if (c.unsafe) {
          final what = c.name.isNotEmpty
              ? 'this use of ${c.name} writes a file'
              : 'it runs a program whose name is not clear';
          if (!notes.contains(what)) notes.add(what);
        } else if (ShellCommandExtractor.exactOnlyCommands.contains(c.name)) {
          final what = '${c.name} always asks';
          if (!notes.contains(what)) notes.add(what);
        } else {
          offer('Bash(${c.name} *)');
        }
      }
      // In syntax that cannot be checked, a word may only look like a
      // program, and allowing it would not stop the next prompt.
      if (parsed.opaque) segmentRules.clear();
      matchedOverridable ??= _matchingOverridable(overridableRules, command);
      final exact = 'Bash($command)';
      return (
        exact: exact,
        broad:
            matchedOverridable ??
            (segmentRules.isEmpty
                ? exact
                : _pickDefaultBroad(segmentRules, savedRules)),
        segmentRules: segmentRules,
        alreadyAllowed: alreadyAllowed,
        note: notes.isEmpty ? null : notes.join('; '),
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
        note: null,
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
    note: null,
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
