import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

/// Switches a worktree to another local branch, or makes a new one.
///
/// The text field filters the list; when what's typed isn't an existing
/// branch it can be created (from the worktree's current commit, keeping
/// uncommitted changes). Git's own refusals (changes that would be
/// overwritten, a branch open in another worktree) are shown as they are.
///
/// Pops `true` when the worktree's branch changed.
class BranchDialog extends StatefulWidget {
  const BranchDialog({super.key, required this.client, required this.worktree});

  final HostClient client;
  final GitWorktreeInfo worktree;

  static Future<bool> show(
    BuildContext context, {
    required HostClient client,
    required GitWorktreeInfo worktree,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) => BranchDialog(client: client, worktree: worktree),
      ) ??
      false;

  @override
  State<BranchDialog> createState() => _BranchDialogState();
}

class _BranchDialogState extends State<BranchDialog> {
  final _name = TextEditingController();
  List<GitBranchInfo>? _branches;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final branches = await widget.client.listBranches(widget.worktree.path);
      if (mounted) setState(() => _branches = branches);
    } catch (e) {
      if (mounted) {
        setState(() {
          _branches = const [];
          _error = _message(e);
        });
      }
    }
  }

  static String _message(Object e) {
    final text = e.toString();
    // The Host's error arrives wrapped ("Bad state: Bad state: Could not…").
    return text.replaceAll(RegExp(r'(Bad state|Exception): '), '');
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _message(e);
        });
      }
    }
  }

  void _switch(GitBranchInfo branch) =>
      _run(() => widget.client.switchBranch(widget.worktree.path, branch.name));

  void _create(String name) =>
      _run(() => widget.client.createBranch(widget.worktree.path, name));

  /// Whether [name] could be a new branch: no spaces or characters git
  /// rejects, not starting with `-` or `/`. Git has the final say.
  static bool _plausibleName(String name) =>
      name.isNotEmpty &&
      !name.startsWith('-') &&
      !name.startsWith('/') &&
      !name.endsWith('/') &&
      !name.endsWith('.lock') &&
      !name.contains('..') &&
      !RegExp(r'[\s~^:?*\[\\]').hasMatch(name);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final branches = _branches;
    final typed = _name.text.trim();
    final query = typed.toLowerCase();
    final shown = [
      for (final b in branches ?? const <GitBranchInfo>[])
        if (query.isEmpty || b.name.toLowerCase().contains(query)) b,
    ];
    final exists = branches?.any((b) => b.name == typed) ?? true;
    final canCreate = !_busy && !exists && _plausibleName(typed);

    return AlertDialog(
      title: Text('Branch · ${widget.worktree.branch ?? 'detached'}'),
      content: SizedBox(
        width: 420,
        height: 380,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('branch-name'),
              controller: _name,
              autofocus: true,
              enabled: !_busy,
              decoration: const InputDecoration(
                labelText: 'Find or create a branch',
                hintText: 'feat/my-feature',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onSubmitted: (_) {
                if (canCreate) _create(typed);
              },
            ),
            if (typed.isNotEmpty && !exists) ...[
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                key: const Key('branch-create'),
                onPressed: canCreate ? () => _create(typed) : null,
                icon: const Icon(Icons.add, size: 16),
                label: Text(
                  _plausibleName(typed)
                      ? 'Create "$typed" and switch to it'
                      : 'Not a valid branch name',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                key: const Key('branch-error'),
                style: TextStyle(color: theme.colorScheme.error, fontSize: 12),
              ),
            ],
            const SizedBox(height: 8),
            Expanded(
              child: branches == null
                  ? const Center(child: CircularProgressIndicator())
                  : shown.isEmpty
                  ? Center(
                      child: Text(
                        branches.isEmpty ? 'No branches.' : 'No match.',
                        style: theme.textTheme.bodySmall,
                      ),
                    )
                  : ListView(
                      children: [for (final b in shown) _tile(b, theme)],
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _tile(GitBranchInfo b, ThemeData theme) {
    // Git allows a branch in one worktree at a time.
    final elsewhere = !b.isCurrent && b.worktreePath != null;
    final subtitle = [
      if (b.lastCommit.isNotEmpty) b.lastCommit,
      if (elsewhere) 'open in ${b.worktreePath}',
    ].join(' · ');
    return ListTile(
      key: Key('branch-${b.name}'),
      dense: true,
      enabled: !_busy && !b.isCurrent && !elsewhere,
      leading: Icon(
        b.isCurrent ? Icons.check : Icons.call_split,
        size: 16,
        color: b.isCurrent ? theme.colorScheme.primary : null,
      ),
      title: Text(
        b.name,
        style: TextStyle(
          fontSize: 13,
          fontWeight: b.isCurrent ? FontWeight.w600 : null,
        ),
      ),
      subtitle: subtitle.isEmpty
          ? null
          : Text(
              subtitle,
              style: const TextStyle(fontSize: 11),
              overflow: TextOverflow.ellipsis,
            ),
      onTap: () => _switch(b),
    );
  }
}
