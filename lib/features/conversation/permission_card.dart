import 'package:codefusion/features/conversation/permission_always_buttons.dart';
import 'package:codefusion/features/conversation/permission_summary.dart';
import 'package:codefusion/features/home/state/pending_permission.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

class PermissionCard extends StatelessWidget {
  const PermissionCard({
    super.key,
    required this.permission,
    required this.onDeny,
    required this.onAllowOnce,
    required this.onAllowAlways,
    this.onRemember,
  });

  final PendingPermission permission;
  final VoidCallback onDeny;
  final VoidCallback onAllowOnce;

  /// Approves every request in this conversation. Shown only when the Host
  /// sent no rules to save ([onRemember] cannot be offered).
  final VoidCallback onAllowAlways;

  /// Saves the answer as the selected Host rules ([PermissionRemember.broad]).
  final void Function(
    bool allow,
    PermissionRemember remember,
    List<String> rules,
  )?
  onRemember;

  @override
  Widget build(BuildContext context) {
    final summary = PermissionSummary.fromPermission(
      permission.toolName,
      permission.description,
    );
    final rule = permission.broadRule ?? permission.exactRule;
    final remember = onRemember;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: Theme.of(context).colorScheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.gpp_maybe, size: 18),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summary.title,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        summary.detail,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            if (rule != null && remember != null)
              PermissionAlwaysButtons(
                rule: rule,
                segmentRules: permission.segmentRules,
                onSelected: remember,
                onDeny: onDeny,
                onAllowOnce: onAllowOnce,
              )
            else
              PermissionAlwaysButtons.actionRow(
                deny: [
                  TextButton(onPressed: onDeny, child: const Text('Deny')),
                ],
                allow: [
                  OutlinedButton(
                    onPressed: onAllowOnce,
                    child: const Text('Allow Once'),
                  ),
                  FilledButton(
                    onPressed: onAllowAlways,
                    child: const Text('Allow Always'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
