import 'package:freezed_annotation/freezed_annotation.dart';

part 'permission_rule.freezed.dart';
part 'permission_rule.g.dart';

/// A tool-permission decision the user saved in CodeFusion ("Always allow" or
/// "Always deny"). Rules live in the Host's `~/.codefusion/permissions.json`,
/// never in the provider's own settings files, and apply only to turns that
/// CodeFusion runs.
@freezed
abstract class PermissionRule with _$PermissionRule {
  const factory PermissionRule({
    required String id,

    /// Claude Code permission syntax, e.g. `Bash(python3 -c *)` or
    /// `Edit(/repo/lib/**)`. A bare tool name matches every use of the tool.
    required String pattern,

    /// `true` for Always allow, `false` for Always deny.
    required bool allow,

    /// Project the rule applies to; `null` applies to every project.
    String? projectId,
    required DateTime createdAt,
  }) = _PermissionRule;

  factory PermissionRule.fromJson(Map<String, Object?> json) =>
      _$PermissionRuleFromJson(json);
}
