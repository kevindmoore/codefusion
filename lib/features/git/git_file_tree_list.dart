import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

class GitFileTreeList extends StatelessWidget {
  const GitFileTreeList({
    super.key,
    required this.files,
    required this.selectedPath,
    required this.reviewedPaths,
    required this.collapsedDirs,
    required this.treeMode,
    required this.isStagedSection,
    required this.emptyText,
    required this.onToggleDir,
    required this.onSelectFile,
    required this.onToggleStage,
    this.onStageWithComment,
  });

  final List<GitChangedFile> files;
  final String? selectedPath;
  final Set<String> reviewedPaths;
  final Set<String> collapsedDirs;
  final bool treeMode;
  final bool isStagedSection;
  final String emptyText;
  final ValueChanged<String> onToggleDir;
  final ValueChanged<String> onSelectFile;
  final ValueChanged<List<String>> onToggleStage;
  final ValueChanged<List<String>>? onStageWithComment;

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) {
      return Center(
        child: Text(emptyText, style: const TextStyle(fontSize: 12)),
      );
    }

    if (!treeMode) {
      return ListView.builder(
        itemCount: files.length,
        itemBuilder: (_, i) => _buildFileTile(files[i], 0),
      );
    }

    final root = _TreeNode(name: '', fullPath: '');
    for (final file in files) {
      final parts = file.path.split('/');
      var node = root;
      for (var i = 0; i < parts.length - 1; i++) {
        final seg = parts[i];
        final nextPath = node.fullPath.isEmpty ? seg : '${node.fullPath}/$seg';
        node = node.children.putIfAbsent(
          seg,
          () => _TreeNode(name: seg, fullPath: nextPath),
        );
      }
      node.files.add(file);
    }

    final rows = <Widget>[];
    void collectRows(_TreeNode node, int depth) {
      final dirNames = node.children.keys.toList()..sort();
      for (final name in dirNames) {
        final child = node.children[name]!;
        rows.add(_buildDirHeader(child, depth));
        if (!collapsedDirs.contains(child.fullPath)) {
          collectRows(child, depth + 1);
        }
      }
      final sortedFiles = [...node.files]
        ..sort((a, b) => a.path.compareTo(b.path));
      for (final file in sortedFiles) {
        rows.add(_buildFileTile(file, depth));
      }
    }

    collectRows(root, 0);
    return ListView.builder(
      itemCount: rows.length,
      itemBuilder: (_, i) => rows[i],
    );
  }

  Widget _buildDirHeader(_TreeNode node, int depth) {
    final dirPaths = node.allFilePaths();
    final isCollapsed = collapsedDirs.contains(node.fullPath);
    return InkWell(
      onTap: () => onToggleDir(node.fullPath),
      child: Padding(
        padding: EdgeInsets.fromLTRB(8.0 + depth * 12.0, 4, 8, 4),
        child: Row(
          children: [
            Icon(
              isCollapsed ? Icons.chevron_right : Icons.expand_more,
              size: 16,
            ),
            const SizedBox(width: 4),
            const Icon(Icons.folder_outlined, size: 15),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                node.name,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              tooltip: isStagedSection ? 'Unstage folder' : 'Stage folder',
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              icon: Icon(
                isStagedSection
                    ? Icons.remove_circle_outline
                    : Icons.add_circle_outline,
                size: 16,
              ),
              onPressed: () => onToggleStage(dirPaths),
            ),
            if (!isStagedSection && onStageWithComment != null) ...[
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Stage folder with Comment',
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                icon: const Icon(Icons.add_comment_outlined, size: 16),
                onPressed: () => onStageWithComment!(dirPaths),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFileTile(GitChangedFile file, int depth) {
    final name = file.path.split('/').last;
    final isSelected = selectedPath == file.path;
    final isReviewed = reviewedPaths.contains(file.path);
    final statusColor = switch (file.status) {
      'A' || '?' => Colors.green,
      'D' => Colors.red,
      _ => Colors.amber,
    };
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.only(left: 12.0 + depth * 12.0, right: 8),
      selected: isSelected,
      leading: Text(
        isStagedSection ? 'S' : file.status,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: isStagedSection ? Colors.green : statusColor,
        ),
      ),
      title: Text(
        name,
        style: const TextStyle(fontSize: 12),
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '+${file.additions} -${file.deletions}',
            style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
          ),
          const SizedBox(width: 10),
          IconButton(
            tooltip: isStagedSection ? 'Unstage staged file' : 'Stage',
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            icon: Icon(
              isStagedSection
                  ? Icons.remove_circle_outline
                  : Icons.add_circle_outline,
              size: 16,
            ),
            onPressed: () => onToggleStage([file.path]),
          ),
          if (!isStagedSection && onStageWithComment != null) ...[
            const SizedBox(width: 6),
            IconButton(
              tooltip: 'Stage with Comment',
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              icon: const Icon(Icons.add_comment_outlined, size: 16),
              onPressed: () => onStageWithComment!([file.path]),
            ),
          ],
          if (isReviewed) ...[
            const SizedBox(width: 6),
            const Icon(Icons.check_circle, size: 14, color: Colors.green),
          ],
        ],
      ),
      onTap: () => onSelectFile(file.path),
    );
  }
}

class _TreeNode {
  _TreeNode({required this.name, required this.fullPath});

  final String name;
  final String fullPath;
  final Map<String, _TreeNode> children = {};
  final List<GitChangedFile> files = [];

  List<String> allFilePaths() => [
    for (final f in files) f.path,
    for (final child in children.values) ...child.allFilePaths(),
  ];
}
