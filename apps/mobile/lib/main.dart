import 'package:codefusion_mobile/mobile_store.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

void main() {
  runApp(CodeFusionMobileApp(store: MobileRemoteStore()));
}

class CodeFusionMobileApp extends StatelessWidget {
  const CodeFusionMobileApp({super.key, required this.store});

  final MobileRemoteStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CodeFusion Mobile',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: MobileShell(store: store),
    );
  }
}

class MobileShell extends StatefulWidget {
  const MobileShell({super.key, required this.store});

  final MobileRemoteStore store;

  @override
  State<MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends State<MobileShell> {
  int _tabIndex = 0;
  final _msgController = TextEditingController();

  @override
  void dispose() {
    _msgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('CodeFusion Remote'),
        actions: [
          SignalBuilder(
            builder: (context) {
              final connected = widget.store.isConnected.value;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Icon(
                  connected ? Icons.cloud_done : Icons.cloud_off,
                  color: connected ? Colors.green : Colors.orange,
                ),
              );
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: [
          _buildProjectsTab(),
          _buildChatTab(),
          _buildChangesTab(),
          _buildRunnersTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.folder), label: 'Projects'),
          NavigationDestination(icon: Icon(Icons.chat), label: 'Chat'),
          NavigationDestination(icon: Icon(Icons.difference), label: 'Changes'),
          NavigationDestination(icon: Icon(Icons.play_arrow), label: 'Runners'),
        ],
      ),
    );
  }

  Widget _buildProjectsTab() {
    return SignalBuilder(
      builder: (context) {
        final projects = widget.store.projects.value;
        if (projects.isEmpty) {
          return const Center(
            child: Text('Pair with a CodeFusion Host to begin.'),
          );
        }
        return ListView.builder(
          itemCount: projects.length,
          itemBuilder: (context, i) {
            final p = projects[i];
            return ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: Text(p.name),
              subtitle: Text(p.rootPath),
              selected: widget.store.selectedProjectId.value == p.id,
              onTap: () => widget.store.selectProject(p.id),
            );
          },
        );
      },
    );
  }

  Widget _buildChatTab() {
    return SignalBuilder(
      builder: (context) {
        final msgs = widget.store.messages.value;
        final perm = widget.store.pendingPermission.value;
        return Column(
          children: [
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: msgs.length,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(msgs[i]),
                ),
              ),
            ),
            if (perm != null)
              Card(
                margin: const EdgeInsets.all(8),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('Approve ${perm.tool}: ${perm.desc}'),
                      ),
                      TextButton(
                        onPressed: () => widget.store.respondPermission(false),
                        child: const Text('Deny'),
                      ),
                      FilledButton(
                        onPressed: () => widget.store.respondPermission(true),
                        child: const Text('Allow'),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      decoration: const InputDecoration(
                        hintText: 'Send remote instruction...',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      final txt = _msgController.text.trim();
                      if (txt.isEmpty) return;
                      _msgController.clear();
                      widget.store.sendInstruction(txt);
                    },
                    child: const Text('Send'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildChangesTab() {
    return SignalBuilder(
      builder: (context) {
        final files = widget.store.changedFiles.value;
        final selected = widget.store.selectedFilePath.value;
        final hunks = selected == null
            ? const <DiffHunk>[]
            : (widget.store.hunksByFile.value[selected] ?? const <DiffHunk>[]);

        return Column(
          children: [
            SizedBox(
              height: 150,
              child: files.isEmpty
                  ? const Center(child: Text('No changed files.'))
                  : ListView.builder(
                      itemCount: files.length,
                      itemBuilder: (_, i) {
                        final f = files[i];
                        return ListTile(
                          dense: true,
                          title: Text(f.path),
                          trailing: Text('+${f.additions} -${f.deletions}'),
                          selected: selected == f.path,
                          onTap: () =>
                              widget.store.selectedFilePath.value = f.path,
                        );
                      },
                    ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                children: [
                  for (final hunk in hunks) ...[
                    Container(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      padding: const EdgeInsets.all(6),
                      child: Text(
                        hunk.header,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                        ),
                      ),
                    ),
                    for (final line in hunk.lines)
                      Container(
                        color: switch (line.kind) {
                          DiffLineKind.add => Colors.green.withValues(
                            alpha: 0.18,
                          ),
                          DiffLineKind.delete => Colors.red.withValues(
                            alpha: 0.18,
                          ),
                          DiffLineKind.context => Colors.transparent,
                        },
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        child: Text(
                          '${line.oldLineNumber ?? line.newLineNumber ?? ''} ${line.content}',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRunnersTab() {
    return SignalBuilder(
      builder: (context) {
        final runners = widget.store.runners.value;
        final statuses = widget.store.runnerStatuses.value;
        return ListView.builder(
          itemCount: runners.length,
          itemBuilder: (_, i) {
            final r = runners[i];
            final running = statuses[r.id] == ProcessStatus.running;
            return ListTile(
              title: Text(r.name),
              subtitle: Text(running ? 'Running' : 'Stopped'),
              trailing: FilledButton.tonal(
                onPressed: () => widget.store.toggleRunner(r),
                child: Text(running ? 'Stop' : 'Start'),
              ),
            );
          },
        );
      },
    );
  }
}
