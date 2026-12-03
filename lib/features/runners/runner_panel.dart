import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/runners/declarative_module_form.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class RunnerPanel extends StatelessWidget {
  const RunnerPanel({super.key, required this.store});

  final WorkspaceStore store;

  Future<void> _showRunnerDialog(
    BuildContext context,
    String projectId, {
    RunnerConfig? existing,
  }) async {
    final modules = store.modules.value;
    if (modules.isEmpty) return;
    var selectedModule = existing != null
        ? modules.firstWhere(
            (m) => m.id == existing.moduleId,
            orElse: () => modules.first,
          )
        : modules.first;
    final initialValues = existing != null
        ? _extractFormValues(existing)
        : const <String, String>{};
    store.refreshFlutterDevices();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          scrollable: true,
          title: Text(
            existing == null
                ? 'Add Run Configuration'
                : 'Edit Run Configuration',
          ),
          content: SizedBox(
            width: 420,
            child: SignalBuilder(
              builder: (context) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<DevelopmentModuleDefinition>(
                    initialValue: selectedModule,
                    decoration: const InputDecoration(
                      labelText: 'Module',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: modules
                        .map(
                          (m) =>
                              DropdownMenuItem(value: m, child: Text(m.name)),
                        )
                        .toList(),
                    onChanged: existing != null
                        ? null
                        : (m) {
                            if (m != null) setState(() => selectedModule = m);
                          },
                  ),
                  const SizedBox(height: 12),
                  DeclarativeModuleForm(
                    key: ValueKey(selectedModule.id),
                    module: selectedModule,
                    devices: store.flutterDevices.value,
                    initialName: existing?.name,
                    initialValues: initialValues,
                    onCancel: () => Navigator.of(ctx).pop(),
                    onSave: (name, values) {
                      final runner = _buildRunnerFromModule(
                        id: existing?.id,
                        projectId: projectId,
                        moduleId: selectedModule.id,
                        name: name.isEmpty ? selectedModule.name : name,
                        values: values,
                      );
                      store.saveRunner(runner);
                      Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Map<String, String> _extractFormValues(RunnerConfig runner) {
    if (runner.moduleId == 'flutter') {
      final args = runner.arguments;
      String argAfter(String flag, String fallback) {
        final idx = args.indexOf(flag);
        return (idx >= 0 && idx + 1 < args.length) ? args[idx + 1] : fallback;
      }

      final mode = args.contains('--profile')
          ? 'profile'
          : (args.contains('--release') ? 'release' : 'debug');
      final defines = args
          .where((a) => a.startsWith('--dart-define'))
          .join(' ');
      return {
        'targetDevice': argAfter('-d', 'macos'),
        'entryPoint': argAfter('-t', 'lib/main.dart'),
        'mode': mode,
        'flavor': argAfter('--flavor', ''),
        'dartDefines': defines,
      };
    }
    return {
      'executable': runner.executable,
      'arguments': runner.arguments.join(' '),
      if (runner.workingDirectory != null)
        'workingDirectory': runner.workingDirectory!,
    };
  }

  RunnerConfig _buildRunnerFromModule({
    String? id,
    required String projectId,
    required String moduleId,
    required String name,
    required Map<String, String> values,
  }) {
    final runnerId = id ?? 'run-${DateTime.now().microsecondsSinceEpoch}';
    final projectRoot = store.selectedProject.value?.rootPath;
    if (moduleId == 'flutter') {
      final device = values['targetDevice'] ?? 'macos';
      final mode = values['mode'] ?? 'debug';
      final entry = values['entryPoint'] ?? 'lib/main.dart';
      final flavor = (values['flavor'] ?? '').trim();
      final rawDefines = (values['dartDefines'] ?? '').trim();
      final defineArgs = <String>[
        if (rawDefines.isNotEmpty)
          for (final token in rawDefines.split(RegExp(r'\s+')))
            if (token.startsWith('--dart-define'))
              token
            else
              '--dart-define=$token',
      ];
      return RunnerConfig(
        id: runnerId,
        projectId: projectId,
        name: name,
        executable: 'flutter',
        arguments: [
          'run',
          '--machine',
          '-d',
          device,
          '--$mode',
          '-t',
          entry,
          if (flavor.isNotEmpty) ...['--flavor', flavor],
          ...defineArgs,
        ],
        workingDirectory: projectRoot,
        moduleId: 'flutter',
      );
    }
    final exe = values['executable'] ?? 'echo';
    final rawArgs = (values['arguments'] ?? '').trim();
    final args = rawArgs.isEmpty
        ? const <String>[]
        : rawArgs.split(RegExp(r'\s+'));
    final dir = (values['workingDirectory'] ?? '').trim();
    return RunnerConfig(
      id: runnerId,
      projectId: projectId,
      name: name,
      executable: exe,
      arguments: args,
      workingDirectory: dir.isNotEmpty ? dir : projectRoot,
      moduleId: moduleId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final project = store.selectedProject.value;
        if (project == null) {
          return const Center(
            child: Text('Select a project to manage runners.'),
          );
        }
        final runners =
            store.runnersByProject.value[project.id] ?? const <RunnerConfig>[];
        final statuses = store.runnerStatuses.value;
        final devices = store.flutterDevices.value;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Run Configurations',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (devices.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Chip(
                        avatar: const Icon(Icons.devices, size: 14),
                        label: Text(
                          '${devices.length} devices',
                          style: const TextStyle(fontSize: 11),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Refresh Flutter Devices',
                    icon: Icon(
                      Icons.devices,
                      size: 18,
                      color: context.cfColors.info,
                    ),
                    onPressed: store.refreshFlutterDevices,
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _showRunnerDialog(context, project.id),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('New Runner'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: runners.isEmpty
                  ? const Center(child: Text('No run configurations yet.'))
                  : ListView.builder(
                      itemCount: runners.length,
                      itemBuilder: (context, i) {
                        final runner = runners[i];
                        final status =
                            statuses[runner.id] ?? ProcessStatus.idle;
                        final isRunning = status == ProcessStatus.running;
                        final isFlutter = runner.moduleId == 'flutter';
                        final logs = store.runnerLogs.value
                            .where((l) => l.processId == runner.id)
                            .toList();
                        final errorLines = logs
                            .where((l) => l.isError)
                            .map((l) => l.line)
                            .toList();
                        final recentLines =
                            (errorLines.isNotEmpty
                                    ? errorLines
                                    : logs.map((l) => l.line).toList())
                                .reversed
                                .take(3)
                                .toList()
                                .reversed
                                .join('\n');

                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              dense: true,
                              leading: Icon(
                                isFlutter
                                    ? Icons.flutter_dash
                                    : Icons.play_circle_outline,
                                color: isRunning
                                    ? context.cfColors.added
                                    : (status == ProcessStatus.failed
                                          ? context.cfColors.removed
                                          : null),
                              ),
                              title: Text(runner.name),
                              subtitle: Text(
                                '${runner.executable} ${runner.arguments.join(' ')} (${status.name})',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11),
                              ),
                              trailing: Wrap(
                                spacing: 4,
                                children: [
                                  if (!isRunning) ...[
                                    IconButton(
                                      tooltip: 'Edit',
                                      icon: Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: context.cfColors.info,
                                      ),
                                      onPressed: () => _showRunnerDialog(
                                        context,
                                        project.id,
                                        existing: runner,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Run',
                                      icon: Icon(
                                        Icons.play_arrow,
                                        size: 18,
                                        color: context.cfColors.added,
                                      ),
                                      onPressed: () =>
                                          store.startRunner(runner),
                                    ),
                                  ] else ...[
                                    if (isFlutter) ...[
                                      IconButton(
                                        tooltip: 'Hot Reload',
                                        icon: Icon(
                                          Icons.bolt,
                                          size: 18,
                                          color: context.cfColors.modified,
                                        ),
                                        onPressed: () =>
                                            store.executeRunnerAction(
                                              runner.id,
                                              'hotReload',
                                            ),
                                      ),
                                      IconButton(
                                        tooltip: 'Hot Restart',
                                        icon: Icon(
                                          Icons.refresh,
                                          size: 18,
                                          color: context.cfColors.removed,
                                        ),
                                        onPressed: () =>
                                            store.executeRunnerAction(
                                              runner.id,
                                              'hotRestart',
                                            ),
                                      ),
                                    ],
                                    IconButton(
                                      tooltip: 'Stop',
                                      icon: Icon(
                                        Icons.stop,
                                        size: 18,
                                        color: context.cfColors.warning,
                                      ),
                                      onPressed: () =>
                                          store.stopRunner(runner.id),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (recentLines.isNotEmpty)
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: SelectableText(
                                  recentLines,
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                    color: status == ProcessStatus.failed
                                        ? Theme.of(context).colorScheme.error
                                        : null,
                                  ),
                                ),
                              ),
                          ],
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
