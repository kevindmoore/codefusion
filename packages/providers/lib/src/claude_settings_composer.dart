import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:core/io.dart';

/// Builds the one settings document CodeFusion hands Claude Code with
/// `--settings`, so a rule the user's settings files deny becomes a prompt in
/// CodeFusion instead of a silent failure.
///
/// Claude Code checks `deny` rules before it asks the host, and no host answer
/// can override one. CodeFusion therefore starts Claude with
/// `--setting-sources ""` (none of the user, project or local files) and
/// passes their merged contents here instead, unchanged except that:
///
/// - every `deny` rule moves to `ask`, so Claude asks CodeFusion; and
/// - [protectedRules] become the only `deny` rules, so they are still refused
///   without a prompt.
///
/// The settings files themselves are only read, never written.
class ClaudeSettingsComposer {
  const ClaudeSettingsComposer._();

  /// The user, project and local settings files, lowest precedence first,
  /// as Claude Code orders them.
  static List<File> sourceFiles(String workingDirectory, {String? home}) {
    final userHome = home ?? PlatformEnv.current.home;
    final paths = PlatformEnv.current.paths;
    return [
      File(paths.join(userHome, '.claude', 'settings.json')),
      File(paths.join(workingDirectory, '.claude', 'settings.json')),
      File(paths.join(workingDirectory, '.claude', 'settings.local.json')),
    ];
  }

  /// Reads and merges [sourceFiles]. Missing or unreadable files are skipped.
  static Map<String, Object?> loadMerged(
    String workingDirectory, {
    String? home,
  }) => _mergeFiles(sourceFiles(workingDirectory, home: home));

  /// Only the project's own files. They may restrict what runs, but what
  /// they allow is not the user's word (see [loadUser]).
  static Map<String, Object?> loadProject(String workingDirectory) =>
      _mergeFiles(sourceFiles(workingDirectory).skip(1));

  static Map<String, Object?> _mergeFiles(Iterable<File> files) {
    var merged = <String, Object?>{};
    for (final file in files) {
      final layer = _readJsonObject(file);
      if (layer != null) merged = merge(merged, layer);
    }
    return merged;
  }

  /// Only the user's own `~/.claude/settings.json`: a project's files come
  /// with its repository, so they are not the user's word.
  static Map<String, Object?> loadUser({String? home}) =>
      _readJsonObject(sourceFiles('', home: home).first) ?? const {};

  /// The [list] (`allow`, `ask` or `deny`) of [settings]' permissions.
  static List<String> rules(Map<String, Object?> settings, String list) =>
      _stringList(_permissions(settings)[list]);

  /// Merges [over] onto [base] the way Claude Code layers settings: objects
  /// merge key by key, lists concatenate without duplicates, and any other
  /// value in [over] replaces the one in [base].
  static Map<String, Object?> merge(
    Map<String, Object?> base,
    Map<String, Object?> over,
  ) {
    final out = Map<String, Object?>.from(base);
    over.forEach((key, value) {
      final existing = out[key];
      if (existing is Map && value is Map) {
        out[key] = merge(
          existing.cast<String, Object?>(),
          value.cast<String, Object?>(),
        );
      } else if (existing is List && value is List) {
        out[key] = [
          ...existing,
          for (final v in value)
            if (!existing.contains(v)) v,
        ];
      } else {
        out[key] = value;
      }
    });
    return out;
  }

  /// Deny rules from [merged] that CodeFusion turns into prompts: every deny
  /// rule that is not also in [protectedRules].
  static List<String> overridableRules(
    Map<String, Object?> merged,
    Iterable<String> protectedRules,
  ) {
    final protectedSet = protectedRules.toSet();
    return [
      for (final rule in _stringList(_permissions(merged)['deny']))
        if (!protectedSet.contains(rule)) rule,
    ];
  }

  /// [merged] with deny rules moved to `ask` and [protectedRules] as the
  /// only deny rules. [removeBelowRootRule] is asked of the Host instead,
  /// which refuses it for everything but temporary files.
  static Map<String, Object?> compose(
    Map<String, Object?> merged,
    List<String> protectedRules,
  ) {
    final permissions = Map<String, Object?>.from(_permissions(merged));
    final ask = _stringList(permissions['ask']);
    permissions['ask'] = [
      ...ask,
      for (final rule in overridableRules(merged, protectedRules))
        if (!ask.contains(rule)) rule,
      if (protectedRules.contains(removeBelowRootRule) &&
          !ask.contains(removeBelowRootRule))
        removeBelowRootRule,
    ];
    permissions['deny'] = [
      for (final rule in protectedRules)
        if (rule != removeBelowRootRule) rule,
    ];
    return {...merged, 'permissions': permissions};
  }

  /// Writes [settings] to an owner-only temporary file for `--settings`.
  /// Settings can carry `env` values, so the file is never world-readable;
  /// the caller deletes it when the turn ends.
  static Future<File> writeTemp(Map<String, Object?> settings) async {
    final dir = await Directory.systemTemp.createTemp('codefusion-claude-');
    if (!Platform.isWindows) {
      await Process.run('chmod', ['700', dir.path], runInShell: false);
    }
    final file = File('${dir.path}/settings.json');
    await file.create();
    if (!Platform.isWindows) {
      await Process.run('chmod', ['600', file.path], runInShell: false);
    }
    await file.writeAsString(jsonEncode(settings));
    return file;
  }

  static Map<String, Object?> _permissions(Map<String, Object?> settings) {
    final value = settings['permissions'];
    return value is Map ? value.cast<String, Object?>() : const {};
  }

  static List<String> _stringList(Object? value) =>
      value is List ? value.whereType<String>().toList() : const [];

  static Map<String, Object?>? _readJsonObject(File file) {
    try {
      if (!file.existsSync()) return null;
      final decoded = jsonDecode(file.readAsStringSync());
      return decoded is Map ? decoded.cast<String, Object?>() : null;
    } catch (e) {
      stderr.writeln('CodeFusion: ignoring unreadable ${file.path}: $e');
      return null;
    }
  }
}
