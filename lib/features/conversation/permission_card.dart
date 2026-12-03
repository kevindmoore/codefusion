import 'package:codefusion/features/conversation/permission_summary.dart';
import 'package:codefusion/features/home/state/pending_permission.dart';
import 'package:material_ui/material_ui.dart';

class PermissionCard extends StatelessWidget {
  const PermissionCard({
    super.key,
    required this.permission,
    required this.onDeny,
    required this.onAllowOnce,
    required this.onAllowAlways,
  });

  final PendingPermission permission;
  final VoidCallback onDeny;
  final VoidCallback onAllowOnce;
  final VoidCallback onAllowAlways;

  @override
  Widget build(BuildContext context) {
    final summary = PermissionSummary.fromPermission(
      permission.toolName,
      permission.description,
    );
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
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  TextButton(onPressed: onDeny, child: const Text('Deny')),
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
            ),
          ],
        ),
      ),
    );
  }
}
