import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class MemoryPanel extends StatelessWidget {
  const MemoryPanel({super.key, required this.store});

  final WorkspaceStore store;

  Future<void> _showAddMemoryDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    var scope = MemoryScope.projectInstruction;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          scrollable: true,
          title: const Text('Add Persistent Knowledge'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<MemoryScope>(
                  initialValue: scope,
                  decoration: const InputDecoration(
                    labelText: 'Scope',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: MemoryScope.values
                      .map(
                        (s) => DropdownMenuItem(value: s, child: Text(s.name)),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => scope = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: contentCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Content',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final title = titleCtrl.text.trim();
                final content = contentCtrl.text.trim();
                if (title.isEmpty || content.isEmpty) return;
                store.saveMemoryEntry(
                  MemoryEntry(
                    id: 'mem-${DateTime.now().microsecondsSinceEpoch}',
                    projectId: store.selectedProjectId.value,
                    scope: scope,
                    title: title,
                    content: content,
                    source: 'codefusion',
                    updatedAt: DateTime.now().toUtc(),
                  ),
                );
                Navigator.of(ctx).pop();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    contentCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final entries = store.memoryEntries.value;
        final intel = store.intelligenceStatus.value;

        return Column(
          children: [
            if (intel != null)
              Container(
                padding: const EdgeInsets.all(8),
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            intel.isInstalled
                                ? 'LifeOS v${intel.version ?? '?'} detected'
                                : 'LifeOS not installed (Standard Mode)',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (intel.isInstalled)
                          Switch(
                            value: intel.isEnabled,
                            onChanged: (v) => store.configureIntelligence(
                              enabled: v,
                              mode: intel.mode,
                            ),
                          ),
                      ],
                    ),
                    if (intel.isInstalled && intel.isEnabled)
                      SegmentedButton<IntelligenceMode>(
                        segments: const [
                          ButtonSegment(
                            value: IntelligenceMode.standard,
                            label: Text('Standard'),
                          ),
                          ButtonSegment(
                            value: IntelligenceMode.wrapped,
                            label: Text('Wrapped'),
                          ),
                          ButtonSegment(
                            value: IntelligenceMode.supervised,
                            label: Text('Supervised'),
                          ),
                        ],
                        selected: {intel.mode},
                        onSelectionChanged: (s) => store.configureIntelligence(
                          enabled: true,
                          mode: s.first,
                        ),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Shared Memory & Rules',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _showAddMemoryDialog(context),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Add'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: entries.isEmpty
                  ? const Center(
                      child: Text(
                        'No memory entries yet.',
                        style: TextStyle(fontSize: 12),
                      ),
                    )
                  : ListView.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, i) {
                        final entry = entries[i];
                        return ListTile(
                          dense: true,
                          title: Text(
                            entry.title,
                            style: const TextStyle(fontSize: 12),
                          ),
                          subtitle: Text(
                            '[${entry.scope.name}] ${entry.content}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, size: 16),
                            onPressed: () => store.deleteMemoryEntry(entry.id),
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
