import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class DiagnosticsPanel extends StatelessWidget {
  const DiagnosticsPanel({super.key, required this.store});

  final WorkspaceStore store;

  Future<void> _runCommand(
    Project project, {
    required String id,
    required String name,
    required List<String> args,
  }) async {
    await store.startRunner(
      RunnerConfig(
        id: id,
        projectId: project.id,
        name: name,
        executable: 'flutter',
        arguments: args,
        workingDirectory: project.rootPath,
        moduleId: 'flutter',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final project = store.selectedProject.value;
        if (project == null) {
          return const Center(
            child: Text('Select a project to run diagnostics or tests.'),
          );
        }

        final logs = store.runnerLogs.value
            .where(
              (l) =>
                  l.processId == 'diag-analyze' || l.processId == 'diag-test',
            )
            .toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _runCommand(
                      project,
                      id: 'diag-analyze',
                      name: 'Flutter Analyze',
                      args: const ['analyze'],
                    ),
                    icon: const Icon(Icons.troubleshoot, size: 16),
                    label: const Text('Analyze'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _runCommand(
                      project,
                      id: 'diag-test',
                      name: 'Flutter Test',
                      args: const ['test'],
                    ),
                    icon: const Icon(Icons.science_outlined, size: 16),
                    label: const Text('Run Tests'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: logs.isEmpty
                  ? const Center(
                      child: Text(
                        'Run Analyze or Tests to view diagnostics.',
                        style: TextStyle(fontSize: 12),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(8),
                      itemCount: logs.length,
                      itemBuilder: (context, i) {
                        final entry = logs[i];
                        return Text(
                          entry.line,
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
                    ),
            ),
          ],
        );
      },
    );
  }
}
