import 'package:codefusion/features/home/state/workspace_store.dart';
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
                TextButton(
                  onPressed: () => widget.store.runnerLogs.value = const [],
                  child: const Text('Clear', style: TextStyle(fontSize: 11)),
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

  Widget _buildRunnerLogs(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final logs = widget.store.runnerLogs.value;
        if (logs.isEmpty) {
          return const Center(
            child: Text('No runner logs yet.', style: TextStyle(fontSize: 12)),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: logs.length,
          itemBuilder: (context, i) {
            final entry = logs[i];
            return SelectableText(
              '[${entry.processId}] ${entry.line}',
              style: TextStyle(
                fontFamily: 'monospace',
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
            fontSize: 11,
            color: isError ? Theme.of(context).colorScheme.error : null,
          ),
        );
      },
    );
  }
}
