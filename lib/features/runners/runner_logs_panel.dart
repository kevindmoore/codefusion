import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

enum _LogSource { runner, hostFile }

/// Fetches the Host log tail. Defaults to asking the Host over the protocol;
/// the desktop app is sandboxed and cannot read the Host's data directory.
typedef HostLogLoader =
    Future<({String? path, bool exists, List<String> lines})> Function();

class RunnerLogsPanel extends StatefulWidget {
  const RunnerLogsPanel({super.key, required this.store, this.hostLogLoader});

  final WorkspaceStore store;
  final HostLogLoader? hostLogLoader;

  @override
  State<RunnerLogsPanel> createState() => _RunnerLogsPanelState();
}

class _RunnerLogsPanelState extends State<RunnerLogsPanel> {
  _LogSource _source = _LogSource.runner;
  List<String> _hostLines = const [];
  String? _hostError;
  bool _loadingHost = false;

  Future<void> _loadHostLog() async {
    setState(() {
      _loadingHost = true;
      _hostError = null;
    });
    try {
      final loader = widget.hostLogLoader ?? widget.store.client.tailHostLog;
      final result = await loader();
      if (!mounted) return;
      setState(() {
        _hostLines = result.lines;
        _hostError = result.exists
            ? null
            : result.path == null
            ? 'The Host has no log file configured.'
            : 'Host log not found at ${result.path}. '
                  'Start the Host with scripts/restart_dev.sh to capture it.';
        _loadingHost = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _hostLines = const [];
        _hostError = 'Could not get the Host log from the Host: $e';
        _loadingHost = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          color: scheme.surfaceContainerLow,
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<_LogSource>(
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                segments: const [
                  ButtonSegment(
                    value: _LogSource.runner,
                    label: Text(
                      'Runner Output',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                  ButtonSegment(
                    value: _LogSource.hostFile,
                    label: Text('Host Log', style: TextStyle(fontSize: 11)),
                  ),
                ],
                selected: {_source},
                onSelectionChanged: (next) {
                  final picked = next.first;
                  setState(() => _source = picked);
                  if (picked == _LogSource.hostFile) {
                    _loadHostLog();
                  }
                },
              ),
              if (_source == _LogSource.runner)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Shrinks, cutting a long runner name short, so a
                    // narrow panel keeps Clear in view.
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: _runnerPicker(),
                      ),
                    ),
                    TextButton(
                      onPressed: _clearRunnerLogs,
                      child: const Text(
                        'Clear',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                )
              else
                IconButton(
                  tooltip: 'Refresh Host Log',
                  icon: const Icon(Icons.refresh, size: 16),
                  onPressed: _loadingHost ? null : _loadHostLog,
                ),
            ],
          ),
        ),
        Expanded(
          child: _source == _LogSource.runner
              ? _buildRunnerLogs(context)
              : _buildHostLog(context),
        ),
      ],
    );
  }

  static bool _owns(String processId, String runnerId) =>
      processId == runnerId || processId.startsWith('$runnerId:');

  /// The selected project's runners, plus the runner being shown if it
  /// belongs to another project (e.g. still running after switching).
  List<RunnerConfig> _runners() {
    final store = widget.store;
    final byProject = store.runnersByProject.value;
    final list = [...?byProject[store.selectedProjectId.value]];
    final shown = store.logRunnerId.value;
    if (shown != null && !list.any((r) => r.id == shown)) {
      final other = byProject.values
          .expand((l) => l)
          .where((r) => r.id == shown)
          .firstOrNull;
      if (other != null) list.add(other);
    }
    return list;
  }

  /// The runner to show: the picked/most recently started one, else the
  /// one with the newest output, else the first. Null shows all output.
  String? _shownRunnerId(List<RunnerConfig> runners) {
    if (runners.isEmpty) return null;
    final picked = widget.store.logRunnerId.value;
    if (runners.any((r) => r.id == picked)) return picked;
    for (final l in widget.store.runnerLogs.value.reversed) {
      for (final r in runners) {
        if (_owns(l.processId, r.id)) return r.id;
      }
    }
    return runners.first.id;
  }

  Widget _runnerPicker() {
    return SignalBuilder(
      builder: (context) {
        final runners = _runners();
        final shown = _shownRunnerId(runners);
        if (shown == null) return const SizedBox.shrink();
        final statuses = widget.store.runnerStatuses.value;
        String label(RunnerConfig r) => statuses[r.id] == ProcessStatus.running
            ? '${r.name} (running)'
            : r.name;
        return DropdownButton<String>(
          key: const ValueKey('runner-log-picker'),
          value: shown,
          isDense: true,
          // Lets the shown name shrink to the room the header has.
          isExpanded: true,
          selectedItemBuilder: (_) => [
            for (final r in runners)
              Text(label(r), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
          underline: const SizedBox.shrink(),
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          items: [
            for (final r in runners)
              DropdownMenuItem(value: r.id, child: Text(label(r))),
          ],
          onChanged: (id) => widget.store.logRunnerId.value = id,
        );
      },
    );
  }

  void _clearRunnerLogs() {
    final shown = _shownRunnerId(_runners());
    if (shown == null) {
      widget.store.runnerLogs.value = const [];
    } else {
      widget.store.clearRunnerLogs(shown);
    }
  }

  Widget _buildRunnerLogs(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final runners = _runners();
        final shown = _shownRunnerId(runners);
        final all = widget.store.runnerLogs.value;
        final logs = shown == null
            ? all
            : [
                for (final l in all)
                  if (_owns(l.processId, shown)) l,
              ];
        if (logs.isEmpty) {
          final name = runners.where((r) => r.id == shown).firstOrNull?.name;
          return Center(
            child: Text(
              name == null
                  ? 'No runner logs yet.'
                  : 'No output from $name yet.',
              style: const TextStyle(fontSize: 12),
            ),
          );
        }
        // Reversed so the list starts at, and stays on, the newest line.
        return ListView.builder(
          reverse: true,
          padding: const EdgeInsets.all(8),
          itemCount: logs.length,
          itemBuilder: (context, i) {
            final entry = logs[logs.length - 1 - i];
            // Task output (e.g. `r1:analyze`) is labeled with its task.
            final label = shown == null
                ? '[${entry.processId}] '
                : entry.processId == shown
                ? ''
                : '[${entry.processId.substring(shown.length + 1)}] ';
            return SelectableText(
              '$label${entry.line}',
              style: TextStyle(
                fontFamily: 'monospace',
                fontFamilyFallback: monoFallback,
                fontSize: 11,
                color: entry.isError
                    ? Theme.of(context).colorScheme.error
                    : null,
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildHostLog(BuildContext context) {
    if (_loadingHost) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (_hostError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(_hostError!, style: const TextStyle(fontSize: 12)),
        ),
      );
    }
    if (_hostLines.isEmpty) {
      return const Center(
        child: Text('Host log is empty.', style: TextStyle(fontSize: 12)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: _hostLines.length,
      itemBuilder: (context, i) {
        final line = _hostLines[i];
        final isError =
            line.contains('ERROR') ||
            line.contains('Exception') ||
            line.contains('Error:');
        return SelectableText(
          line,
          style: TextStyle(
            fontFamily: 'monospace',
            fontFamilyFallback: monoFallback,
            fontSize: 11,
            color: isError ? Theme.of(context).colorScheme.error : null,
          ),
        );
      },
    );
  }
}
