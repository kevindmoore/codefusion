import 'dart:convert';

import 'package:codefusion_host/src/permission_broker.dart';
import 'package:codefusion_host/src/permissions/permission_rule_matcher.dart';
import 'package:codefusion_host/src/permissions/permission_store.dart';
import 'package:codefusion_host/src/permissions/permission_suggester.dart';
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
  HostPermissionHandler({required this.store, PermissionBroker? broker})
    : broker = broker ?? PermissionBroker();

  final PermissionStore store;
  final PermissionBroker broker;

  Future<List<String>> protectedRules() => store.protectedRules();

  /// Decides one request. [ask] is called only when no saved rule answers
  /// it; an "Always" answer is then saved for [projectId].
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
    );
    if (verdict != null) return verdict;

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
      case HostMethods.permissionRulesDelete:
        return {'deleted': await store.delete(payload['id'] as String)};
    }
    throw StateError('Unknown permission method: $method');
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
