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

  Future<bool> deletePermissionRule(String id) async {
    final res = await request(HostMethods.permissionRulesDelete, {'id': id});
    return res['deleted'] == true;
  }
}
