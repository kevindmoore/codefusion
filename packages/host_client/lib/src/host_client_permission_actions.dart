import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

/// Saved permission rules and the protected list, as the Host reports them.
typedef PermissionRuleList = ({
  List<String> protectedRules,
  List<PermissionRule> rules,
});

extension HostClientPermissionActions on HostClient {
  Future<PermissionRuleList> listPermissionRules() async {
    final res = await request(HostMethods.permissionRulesList);
    return (
      protectedRules: ((res['protected'] as List?) ?? const [])
          .whereType<String>()
          .toList(),
      rules: [
        for (final r in (res['rules'] as List?) ?? const [])
          PermissionRule.fromJson((r as Map).cast<String, Object?>()),
      ],
    );
  }

  /// The prompts waiting for the user right now, as `permission.requested`
  /// payloads. An older Host without the method has none to give.
  Future<List<Map<String, Object?>>> pendingPermissionRequests() async {
    final res = await request(HostMethods.permissionPending);
    return [
      for (final r in (res['requests'] as List?) ?? const [])
        if (r is Map) r.cast<String, Object?>(),
    ];
  }

  /// The projects in danger mode, or `null` from a Host that keeps none.
  Future<Set<String>?> dangerProjects() async {
    final res = await request(HostMethods.permissionDangerList);
    final ids = res['projectIds'];
    return ids is List ? ids.whereType<String>().toSet() : null;
  }

  Future<void> setDangerProject(String projectId, {required bool enabled}) =>
      request(HostMethods.permissionDangerSet, {
        'projectId': projectId,
        'enabled': enabled,
      });

  Future<bool> deletePermissionRule(String id) async {
    final res = await request(HostMethods.permissionRulesDelete, {'id': id});
    return res['deleted'] == true;
  }
}
