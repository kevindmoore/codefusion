import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class RunnerLogsPanel extends StatelessWidget {
  const RunnerLogsPanel({super.key, required this.store});

  final WorkspaceStore store;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final logs = store.runnerLogs.value;
        if (logs.isEmpty) {
          return const Center(
            child: Text('No runner logs yet.', style: TextStyle(fontSize: 12)),
          );
        }
        return Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              child: Row(
                children: [
                  Text(
                    '${logs.length} log lines',
                    style: const TextStyle(fontSize: 11),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => store.runnerLogs.value = const [],
                    child: const Text('Clear', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(8),
                itemCount: logs.length,
                itemBuilder: (context, i) {
                  final entry = logs[i];
                  return Text(
                    '[${entry.processId}] ${entry.line}',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: entry.isError ? Colors.redAccent : null,
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
