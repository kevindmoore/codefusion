import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/runners/declarative_module_form.dart';
import 'package:codefusion/features/runners/runner_tile.dart';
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
        ? RunnerConfigBuilder.valuesOf(existing)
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
                    onRefreshDevices: store.refreshFlutterDevices,
                    initialName: existing?.name,
                    initialValues: initialValues,
                    projectRoot: store.selectedProject.value?.rootPath,
                    onCancel: () => Navigator.of(ctx).pop(),
                    onSave: (name, values) {
                      final runner = RunnerConfigBuilder.build(
                        id:
                            existing?.id ??
                            'run-${DateTime.now().microsecondsSinceEpoch}',
                        projectId: projectId,
                        moduleId: selectedModule.id,
                        name: name.isEmpty ? selectedModule.name : name,
                        values: values,
                        projectRoot: store.selectedProject.value?.rootPath,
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
        final devices = store.flutterDevices.value;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              // A narrow panel (a split window) keeps the buttons and lets
              // the title shrink: the device count moves into the refresh
              // button's tooltip and "New Runner" becomes an icon.
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final narrow = constraints.maxWidth < 420;
                  void addRunner() => _showRunnerDialog(context, project.id);
                  return Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Run Configurations · ${project.name}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (devices.isNotEmpty && !narrow)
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
                        tooltip: narrow && devices.isNotEmpty
                            ? 'Refresh Flutter Devices '
                                  '(${devices.length} found)'
                            : 'Refresh Flutter Devices',
                        icon: Icon(
                          Icons.devices,
                          size: 18,
                          color: context.cfColors.info,
                        ),
                        onPressed: store.refreshFlutterDevices,
                      ),
                      if (narrow)
                        IconButton.filledTonal(
                          tooltip: 'New Runner',
                          onPressed: addRunner,
                          icon: const Icon(Icons.add, size: 18),
                        )
                      else
                        FilledButton.tonalIcon(
                          onPressed: addRunner,
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('New Runner'),
                        ),
                    ],
                  );
                },
              ),
            ),
            Expanded(
              child: runners.isEmpty
                  ? const Center(child: Text('No run configurations yet.'))
                  : ListView.builder(
                      itemCount: runners.length,
                      itemBuilder: (context, i) => RunnerTile(
                        store: store,
                        runner: runners[i],
                        onEdit: () => _showRunnerDialog(
                          context,
                          project.id,
                          existing: runners[i],
                        ),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}
