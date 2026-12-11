import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

/// Lists the "Always allow" / "Always deny" rules saved from permission
/// prompts, with a way to remove each, and the protected commands that are
/// refused without asking. The Host keeps both in
/// `~/.codefusion/permissions.json`.
Future<void> showPermissionRulesDialog(
  BuildContext context,
  WorkspaceStore store,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => PermissionRulesDialog(store: store),
  );
}

class PermissionRulesDialog extends StatefulWidget {
  const PermissionRulesDialog({super.key, required this.store});

  final WorkspaceStore store;

  @override
  State<PermissionRulesDialog> createState() => _PermissionRulesDialogState();
}

class _PermissionRulesDialogState extends State<PermissionRulesDialog> {
  PermissionRuleList? _list;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final list = await widget.store.client.listPermissionRules();
      if (mounted) setState(() => _list = list);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _delete(PermissionRule rule) async {
    await widget.store.client.deletePermissionRule(rule.id);
    await _reload();
  }

  String _scope(PermissionRule rule) {
    if (rule.projectId == null) return 'All projects';
    for (final p in widget.store.projects.value) {
      if (p.id == rule.projectId) return p.name;
    }
    return 'Removed project';
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    const mono = TextStyle(
      fontSize: 12,
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
    );
    return AlertDialog(
      title: const Text('Tool permissions'),
      content: SizedBox(
        width: 560,
        child: _error != null
            ? Text(_error!)
            : list == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                shrinkWrap: true,
                children: [
                  const Text(
                    'Saved answers',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (list.rules.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'None yet. Use "Always Allow" or "Always Deny" on a prompt.',
                      ),
                    ),
                  for (final rule in list.rules)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        rule.allow ? Icons.check_circle : Icons.block,
                        size: 18,
                      ),
                      title: Text(rule.pattern, style: mono),
                      subtitle: Text(
                        '${rule.allow ? 'Always allow' : 'Always deny'}'
                        ' · ${_scope(rule)}',
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove rule',
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () => _delete(rule),
                      ),
                    ),
                  const SizedBox(height: 12),
                  const Text(
                    'Protected (refused without asking)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const Text(
                    'Edit ~/.codefusion/permissions.json to change this list.',
                    style: TextStyle(fontSize: 11),
                  ),
                  for (final rule in list.protectedRules)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(rule, style: mono),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
