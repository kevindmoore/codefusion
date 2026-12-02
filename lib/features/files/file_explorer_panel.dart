import 'dart:io';

import 'package:codefusion/features/git/syntax_highlighter.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class FileExplorerPanel extends StatefulWidget {
  const FileExplorerPanel({super.key, required this.store});

  final WorkspaceStore store;

  @override
  State<FileExplorerPanel> createState() => _FileExplorerPanelState();
}

class _FileExplorerPanelState extends State<FileExplorerPanel> {
  String _query = '';
  String? _selectedFilePath;
  List<String> _lines = const [];
  final Set<String> _expandedDirs = {};

  List<FileSystemEntity> _sortedChildren(String dirPath) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) return const [];
    final entries = <FileSystemEntity>[];
    for (final entity in dir.listSync(followLinks: false)) {
      final name = entity.path.split('/').last;
      if (name.startsWith('.') || name == 'build' || name == 'node_modules') {
        continue;
      }
      if (_query.isEmpty ||
          entity is Directory ||
          name.toLowerCase().contains(_query.toLowerCase())) {
        entries.add(entity);
      }
    }
    entries.sort((a, b) {
      final aDir = a is Directory ? 0 : 1;
      final bDir = b is Directory ? 0 : 1;
      if (aDir != bDir) return aDir.compareTo(bDir);
      return a.path.compareTo(b.path);
    });
    return entries;
  }

  List<Widget> _buildTreeRows(String dirPath, int depth) {
    final rows = <Widget>[];
    for (final e in _sortedChildren(dirPath)) {
      final name = e.path.split('/').last;
      final isDir = e is Directory;
      final isExpanded = _expandedDirs.contains(e.path);
      rows.add(
        InkWell(
          onTap: () {
            if (isDir) {
              setState(() {
                if (isExpanded) {
                  _expandedDirs.remove(e.path);
                } else {
                  _expandedDirs.add(e.path);
                }
              });
            } else {
              _openFile(e.path);
            }
          },
          child: Container(
            color: _selectedFilePath == e.path
                ? Theme.of(context).colorScheme.primaryContainer
                      .withValues(alpha: 0.4)
                : null,
            padding: EdgeInsets.only(
              left: 8.0 + depth * 14.0,
              right: 8,
              top: 4,
              bottom: 4,
            ),
            child: Row(
              children: [
                Icon(
                  isDir
                      ? (isExpanded ? Icons.expand_more : Icons.chevron_right)
                      : Icons.description_outlined,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (isDir && isExpanded) {
        rows.addAll(_buildTreeRows(e.path, depth + 1));
      }
    }
    return rows;
  }

  void _openFile(String path) {
    final file = File(path);
    if (!file.existsSync()) return;
    setState(() {
      _selectedFilePath = path;
      _lines = file.readAsLinesSync();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final project = widget.store.selectedProject.value;
        if (project == null) {
          return const Center(child: Text('Select a project to browse files.'));
        }
        final treeRows = _buildTreeRows(project.rootPath, 0);
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return Row(
          children: [
            SizedBox(
              width: 240,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(6),
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Filter files...',
                        isDense: true,
                        prefixIcon: Icon(Icons.search, size: 16),
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ),
                  Expanded(child: ListView(children: treeRows)),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: _selectedFilePath == null
                  ? const Center(child: Text('Select a file to view source.'))
                  : Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerLow,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _selectedFilePath!,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Open in External Editor',
                                icon: const Icon(Icons.open_in_new, size: 16),
                                onPressed: () =>
                                    widget.store.openInExternalEditor(
                                      _selectedFilePath!,
                                      line: 1,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView.builder(
                            itemCount: _lines.length,
                            itemBuilder: (_, idx) => Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 1,
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 42,
                                    child: Text(
                                      '${idx + 1}',
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 11,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: SelectableText.rich(
                                        CodeSyntaxHighlighter.instance
                                            .highlightLine(
                                              _lines[idx],
                                              filePath: _selectedFilePath!,
                                              isDark: isDark,
                                            ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}
