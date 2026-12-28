import 'dart:convert';

import 'package:codefusion_host/src/permission_broker.dart';
import 'package:codefusion_host/src/permissions/danger_project_store.dart';
import 'package:codefusion_host/src/permissions/permission_rule_matcher.dart';
import 'package:codefusion_host/src/permissions/permission_store.dart';
import 'package:codefusion_host/src/permissions/permission_suggester.dart';
import 'package:codefusion_host/src/permissions/reader_commands.dart';
import 'package:codefusion_host/src/permissions/temp_remove.dart';
import 'package:core/core.dart';
import 'package:core/io.dart';
import 'package:providers/providers.dart';

/// Shows the user a permission prompt and waits for the answer.
typedef PermissionAsk = Future<PermissionResponse> Function(
  PermissionSuggestion suggestion,
);

/// Answers provider permission requests: saved rules first, otherwise the
/// user, whose "Always" answers are saved for next time. Also serves the
/// `permission.*` Host methods.
class HostPermissionHandler {
  HostPermissionHandler({
    required this.store,
    PermissionBroker? broker,
    DangerProjectStore? dangerProjects,
    this.userSettings = ClaudeSettingsComposer.loadUser,
    this.onDangerChanged,
  }) : broker = broker ?? PermissionBroker(),
       dangerProjects = dangerProjects ?? DangerProjectStore.beside(store.file);

  static const methods = {
    HostMethods.permissionRespond,
    HostMethods.permissionPending,
    HostMethods.permissionRulesList,
    HostMethods.permissionRulesDelete,
    HostMethods.permissionDangerList,
    HostMethods.permissionDangerSet,
  };

  final PermissionStore store;
  final PermissionBroker broker;

  /// Projects whose requests are approved without asking.
  final DangerProjectStore dangerProjects;

  /// Reads the user's own `~/.claude/settings.json`. Tests replace it.
  final Map<String, Object?> Function() userSettings;

  /// Hears each change of danger mode, to tell every client.
  void Function(String projectId, {required bool enabled})? onDangerChanged;

  Future<List<String>> protectedRules() => store.protectedRules();

  /// Decides one request. [ask] is called only when no saved rule answers
  /// it; an "Always" answer is then saved for [projectId]. When
  /// [projectId] is in danger mode it is called only for an `rm -rf`
  /// outside `/tmp` (see [TempRemove]);
  /// protected and "Always deny" rules still refuse.
  Future<bool> decide({
    required String toolName,
    required String description,
    required String? projectId,
    required String workingDirectory,
    required PermissionAsk ask,
  }) async {
    final input = _parseInput(description);
    final userHome = PlatformEnv.current.home;
    final home = userHome.isEmpty ? null : userHome;
    final saved = await store.rulesFor(projectId);
    final protected = await store.protectedRules();
    final command = input['command'];
    final user = toolName == 'Bash'
        ? userSettings()
        : const <String, Object?>{};
    final readers = toolName == 'Bash' && command is String
        ? ReaderCommands.allowedFor(
            command,
            rules: await store.allRules(),
            userAllows: ClaudeSettingsComposer.rules(user, 'allow'),
            // A project may not allow a reader, but it may restrict one.
            asks: [
              for (final settings in [
                user,
                ClaudeSettingsComposer.loadProject(workingDirectory),
              ]) ...[
                ...ClaudeSettingsComposer.rules(settings, 'ask'),
                ...ClaudeSettingsComposer.rules(settings, 'deny'),
              ],
            ],
          )
        : const <String>{};
    // Protected rules are refused for every provider, not only for Claude
    // (which also gets them as `--settings` deny entries).
    final verdict = PermissionRuleMatcher.evaluate(
      [
        ...saved,
        for (final pattern in protected)
          PermissionRule(
            id: 'protected:$pattern',
            pattern: pattern,
            allow: false,
            createdAt: DateTime.utc(2026),
          ),
      ],
      toolName,
      input,
      home: home,
      root: workingDirectory,
      readers: readers,
    );
    if (verdict != null) return verdict;
    if (projectId != null &&
        dangerProjects.contains(projectId) &&
        !(toolName == 'Bash' &&
            TempRemove.forcedElsewhere(
              command is String ? command : description,
              root: workingDirectory,
            ))) {
      return true;
    }

    final overridable = ClaudeSettingsComposer.overridableRules(
      ClaudeSettingsComposer.loadMerged(workingDirectory),
      protected,
    );
    final suggestion = PermissionSuggester.suggest(
      toolName,
      input,
      overridableRules: overridable,
      savedRules: saved,
      home: home,
      root: workingDirectory,
      readers: readers,
    );
    final response = await ask(suggestion);
    if (response.remember != PermissionRemember.none) {
      final now = DateTime.now().toUtc();
      final chosen = response.rules.toSet().toList();
      // Denying a compound command must not block every tool in it: one
      // "Always Deny" on `mkdir … && cat … | dart …` would otherwise refuse
      // all later `cat` and `dart` commands without asking. Several rules
      // on a denial save just this exact command; one rule the user picked
      // out on purpose is still saved as asked.
      final patterns = !response.approved && chosen.length > 1
          ? [suggestion.exact]
          : chosen.isNotEmpty
          ? chosen
          : [
              response.remember == PermissionRemember.exact
                  ? suggestion.exact
                  : suggestion.broad,
            ];
      // One allowed command line would hardly ever match again.
      if (response.approved && toolName == 'Bash') {
        patterns.removeWhere((p) => !p.endsWith('*)'));
      }
      for (var i = 0; i < patterns.length; i++) {
        await store.add(
          PermissionRule(
            id: 'perm-${now.microsecondsSinceEpoch}-$i',
            pattern: patterns[i],
            allow: response.approved,
            projectId: projectId,
            createdAt: now,
          ),
        );
      }
    }
    return response.approved;
  }

  Future<Map<String, Object?>> handle(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.permissionRespond:
        final reqId = payload['requestId'] as String;
        final approved = payload['approved'] == true;
        final remember =
            PermissionRemember.values
                .asNameMap()[payload['remember'] as String? ?? ''] ??
            PermissionRemember.none;
        final rules = ((payload['rules'] as List?) ?? const [])
            .whereType<String>()
            .map((r) => r.trim())
            .where((r) => r.isNotEmpty)
            .toList();
        final answers = <String, String>{
          for (final e in ((payload['answers'] as Map?) ?? const {}).entries)
            if (e.key is String && e.value is String)
              e.key as String: e.value as String,
        };
        broker.resolve(
          reqId,
          approved,
          remember: remember,
          rules: rules,
          answers: answers,
        );
        return {'requestId': reqId, 'approved': approved};
      case HostMethods.permissionPending:
        return {'requests': broker.shown};
      case HostMethods.permissionRulesList:
        return {
          'protected': await store.protectedRules(),
          'rules': [for (final r in await store.allRules()) r.toJson()],
        };
      case HostMethods.permissionDangerList:
        return {'projectIds': dangerProjects.ids};
      case HostMethods.permissionDangerSet:
        final id = payload['projectId'] as String;
        setDanger(id, enabled: payload['enabled'] == true);
        return {'projectIds': dangerProjects.ids};
      case HostMethods.permissionRulesDelete:
        return {'deleted': await store.delete(payload['id'] as String)};
    }
    throw StateError('Unknown permission method: $method');
  }

  /// Turns danger mode on or off for a project and tells every client.
  void setDanger(String projectId, {required bool enabled}) {
    try {
      dangerProjects.set(projectId, enabled: enabled);
    } finally {
      onDangerChanged?.call(projectId, enabled: enabled);
    }
  }

  /// Providers send tool input as JSON; anything else has no fields to match.
  static Map<String, Object?> _parseInput(String description) {
    try {
      final decoded = jsonDecode(description);
      if (decoded is Map) return decoded.cast<String, Object?>();
    } catch (_) {}
    return const {};
  }
}
