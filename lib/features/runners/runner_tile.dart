import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// One saved run configuration: its status, controls, analyze/test results,
/// the address it serves on, and its latest output.
class RunnerTile extends StatelessWidget {
  const RunnerTile({
    super.key,
    required this.store,
    required this.runner,
    required this.onEdit,
  });

  final WorkspaceStore store;
  final RunnerConfig runner;
  final VoidCallback onEdit;

  static const _tasks = {'analyze': 'Analyze', 'test': 'Test'};

  /// A local address in the output, e.g. a dev server's or Flutter web's.
  static final _localUrl = RegExp(
    r'https?://(?:localhost|127\.0\.0\.1|0\.0\.0\.0|\[::1\])(?::\d+)?[^\s"\x27)]*',
  );

  bool _ownsLog(String processId) =>
      processId == runner.id || processId.startsWith('${runner.id}:');

  Future<void> _act(BuildContext context, String action) async {
    final problem = await store.executeRunnerAction(runner, action);
    if (problem != null && context.mounted) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(problem)));
    }
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete run configuration?'),
        content: Text(
          '"${runner.name}" will be removed. If it is running, it is '
          'stopped first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await store.deleteRunner(runner);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(
          context,
        )?.showSnackBar(SnackBar(content: Text('Could not delete runner: $e')));
      }
    }
  }

  /// Tiles are built lazily by the runner list, outside the panel's own
  /// `SignalBuilder`, so each one tracks the status and log signals itself.
  @override
  Widget build(BuildContext context) => SignalBuilder(builder: _content);

  Widget _content(BuildContext context) {
    final colors = context.cfColors;
    final scheme = Theme.of(context).colorScheme;
    final statuses = store.runnerStatuses.value;
    final status = statuses[runner.id] ?? ProcessStatus.idle;
    final isRunning = status == ProcessStatus.running;
    final isFlutter = runner.moduleId == 'flutter';
    final isStarting =
        isRunning && store.runnerStart.starting.value.contains(runner.id);
    final logs = [
      for (final l in store.runnerLogs.value)
        if (_ownsLog(l.processId)) l,
    ];
    final url = logs.reversed
        .map((l) => _localUrl.firstMatch(l.line)?.group(0))
        .nonNulls
        .firstOrNull;
    final errors = [
      for (final l in logs)
        if (l.isError) l.line,
    ];
    final recent = (errors.isNotEmpty ? errors : [for (final l in logs) l.line])
        .reversed
        .take(3)
        .toList()
        .reversed
        .join('\n');

    final taskChips = [
      for (final MapEntry(key: task, value: label) in _tasks.entries)
        if (statuses[ProcessTask.id(runner.id, task)] case final s?)
          _TaskChip(label: label, status: s),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          dense: true,
          leading: Icon(
            isFlutter ? Icons.flutter_dash : Icons.play_circle_outline,
            color: isRunning
                ? colors.added
                : (status == ProcessStatus.failed ? colors.removed : null),
          ),
          title: Text(runner.name),
          subtitle: Text(
            '${runner.executable} ${RunnerArgs.join(runner.arguments)} '
            '(${isStarting ? 'starting…' : status.name})',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11),
          ),
          trailing: Wrap(
            spacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!isRunning)
                IconButton(
                  tooltip: 'Run',
                  icon: Icon(Icons.play_arrow, size: 18, color: colors.added),
                  onPressed: () => store.startRunner(runner),
                )
              else ...[
                if (isStarting)
                  // The Run button, disabled and replaced by progress.
                  const IconButton(
                    tooltip: 'Starting…',
                    onPressed: null,
                    icon: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else if (isFlutter) ...[
                  IconButton(
                    tooltip: 'Hot Reload',
                    icon: Icon(Icons.bolt, size: 18, color: colors.modified),
                    onPressed: () => _act(context, 'hotReload'),
                  ),
                  IconButton(
                    tooltip: 'Hot Restart',
                    icon: Icon(Icons.refresh, size: 18, color: colors.removed),
                    onPressed: () => _act(context, 'hotRestart'),
                  ),
                ],
                IconButton(
                  tooltip: 'Stop',
                  icon: Icon(Icons.stop, size: 18, color: colors.warning),
                  onPressed: () => store.stopRunner(runner.id),
                ),
              ],
              PopupMenuButton<String>(
                tooltip: 'More',
                icon: const Icon(Icons.more_vert, size: 18),
                onSelected: (choice) => switch (choice) {
                  'edit' => onEdit(),
                  'delete' => _delete(context),
                  _ => _act(context, choice),
                },
                itemBuilder: (_) => [
                  if (isFlutter)
                    for (final task in _tasks.keys)
                      PopupMenuItem(
                        value: task,
                        enabled:
                            statuses[ProcessTask.id(runner.id, task)] !=
                            ProcessStatus.running,
                        child: Text('Run flutter $task'),
                      ),
                  PopupMenuItem(
                    value: 'edit',
                    enabled: !isRunning,
                    child: const Text('Edit'),
                  ),
                  const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
        ),
        if (isStarting)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: LinearProgressIndicator(minHeight: 3),
          ),
        if (taskChips.isNotEmpty || url != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ...taskChips,
                if (url != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.link, size: 14, color: colors.info),
                      const SizedBox(width: 4),
                      // A long address wraps in a narrow panel.
                      Flexible(
                        child: SelectableText(
                          url,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        if (recent.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(6),
            ),
            child: SelectableText(
              recent,
              style: TextStyle(
                fontFamily: 'monospace',
                fontFamilyFallback: monoFallback,
                fontSize: 11,
                color: errors.isNotEmpty ? scheme.error : null,
              ),
            ),
          ),
      ],
    );
  }
}

class _TaskChip extends StatelessWidget {
  const _TaskChip({required this.label, required this.status});

  final String label;
  final ProcessStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.cfColors;
    final (text, color) = switch (status) {
      ProcessStatus.running => ('$label running…', colors.info),
      ProcessStatus.completed => ('$label passed', colors.added),
      ProcessStatus.cancelled => ('$label stopped', colors.warning),
      _ => ('$label failed', colors.removed),
    };
    return Chip(
      visualDensity: VisualDensity.compact,
      avatar: status == ProcessStatus.running
          ? const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(Icons.circle, size: 10, color: color),
      label: Text(text, style: const TextStyle(fontSize: 11)),
    );
  }
}
