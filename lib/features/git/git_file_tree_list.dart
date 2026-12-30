import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/hover_reveal.dart';
import 'package:codefusion/features/conversation/code_block_bubble.dart';
import 'package:codefusion/features/conversation/file_reference.dart';
import 'package:codefusion/features/git/git_status_badge.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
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
    this.onEditFile,
    this.onOpenExternal,
    this.externalEditorName = 'External Editor',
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

  /// Opens the file in CodeFusion's own text editor. Not offered for
  /// deleted files.
  final ValueChanged<String>? onEditFile;

  /// Opens the file in the user's chosen editor ([externalEditorName]).
  /// Not offered for deleted files.
  final ValueChanged<String>? onOpenExternal;
  final String externalEditorName;

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) {
      return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: constraints.maxHeight,
            child: Center(
              child: Text(emptyText, style: const TextStyle(fontSize: 12)),
            ),
          ),
        ),
      );
    }

    if (!treeMode) {
      return _ScrollbarList(
        itemCount: files.length,
        itemBuilder: (context, i) => _buildFileTile(context, files[i], 0),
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
        // Fold chains of folders that hold only one sub-folder into a single
        // row (`android/app/src/main/res`), so deep trees do not fill the
        // panel with folder headers and hide every other change.
        var child = node.children[name]!;
        var label = child.name;
        while (child.files.isEmpty && child.children.length == 1) {
          child = child.children.values.single;
          label = '$label/${child.name}';
        }
        rows.add(_buildDirHeader(child, depth, label));
        if (!collapsedDirs.contains(child.fullPath)) {
          collectRows(child, depth + 1);
        }
      }
      final sortedFiles = [...node.files]
        ..sort((a, b) => a.path.compareTo(b.path));
      for (final file in sortedFiles) {
        rows.add(_buildFileTile(context, file, depth));
      }
    }

    collectRows(root, 0);
    return _ScrollbarList(
      itemCount: rows.length,
      itemBuilder: (_, i) => rows[i],
    );
  }

  Widget _buildDirHeader(_TreeNode node, int depth, String label) {
    final dirPaths = node.allFilePaths();
    final isCollapsed = collapsedDirs.contains(node.fullPath);
    return HoverReveal(
      builder: (context, revealed) {
        final muted = Theme.of(context).colorScheme.onSurfaceVariant;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            onTap: () => onToggleDir(node.fullPath),
            child: Padding(
              padding: EdgeInsets.fromLTRB(6.0 + depth * 12.0, 2, 4, 2),
              child: Row(
                children: [
                  Icon(
                    isCollapsed ? Icons.chevron_right : Icons.expand_more,
                    size: 16,
                    color: muted,
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.folder_outlined, size: 15, color: muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: muted,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  HoverReveal.actions(
                    revealed: revealed,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: _stageActions(
                        paths: dirPaths,
                        stageTooltip: isStagedSection
                            ? 'Unstage folder'
                            : 'Stage folder',
                        commentTooltip: 'Stage folder with Comment',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFileTile(BuildContext context, GitChangedFile file, int depth) {
    final name = file.path.split('/').last;
    final isSelected = selectedPath == file.path;
    final isReviewed = reviewedPaths.contains(file.path);
    final badgeColor = isStagedSection
        ? context.cfColors.added
        : GitStatusBadge.colorFor(context, file.status);
    return HoverReveal(
      alwaysShow: isSelected,
      builder: (context, revealed) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        child: LayoutBuilder(
          builder: (context, box) => ListTile(
            dense: true,
            visualDensity: const VisualDensity(vertical: -3),
            contentPadding: EdgeInsets.only(left: 6.0 + depth * 12.0, right: 4),
            selected: isSelected,
            leading: GitStatusBadge(
              label: isStagedSection ? 'S' : file.status,
              color: badgeColor,
            ),
            minLeadingWidth: 18,
            title: Text(
              name,
              style: const TextStyle(fontSize: 12),
              overflow: TextOverflow.ellipsis,
            ),
            trailing: _fileTrailing(
              context,
              file,
              isReviewed,
              revealed,
              narrow: box.maxWidth < _narrowRowWidth,
            ),
            onTap: () => onSelectFile(file.path),
          ),
        ),
      ),
    );
  }

  /// Narrower than this, a file row keeps only its Stage button and puts
  /// its other actions in a menu, so the name still has room.
  static const _narrowRowWidth = 360.0;

  Widget _fileTrailing(
    BuildContext context,
    GitChangedFile file,
    bool isReviewed,
    bool revealed, {
    required bool narrow,
  }) {
    final cf = context.cfColors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '+${file.additions}',
                style: TextStyle(color: cf.added),
              ),
              const TextSpan(text: ' '),
              TextSpan(
                text: '−${file.deletions}',
                style: TextStyle(color: cf.removed),
              ),
            ],
          ),
          style: const TextStyle(
            fontSize: 11,
            fontFamily: 'monospace',
            fontFamilyFallback: monoFallback,
          ),
        ),
        if (isReviewed) ...[
          const SizedBox(width: 6),
          Icon(Icons.check_circle, size: 14, color: cf.added),
        ],
        const SizedBox(width: 6),
        HoverReveal.actions(
          revealed: revealed,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: narrow ? _narrowFileActions(file) : _fileActions(file),
          ),
        ),
      ],
    );
  }

  /// Stage (or Unstage), then the rest of [_fileActions] in a menu.
  List<Widget> _narrowFileActions(GitChangedFile file) {
    final editable = file.status != 'D';
    final paths = [file.path];
    return [
      _stageActions(
        paths: paths,
        stageTooltip: isStagedSection ? 'Unstage staged file' : 'Stage',
        commentTooltip: 'Stage with Comment',
      ).first,
      PopupMenuButton<VoidCallback>(
        tooltip: 'More actions',
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 160),
        icon: const Icon(Icons.more_vert, size: 15),
        style: IconButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.all(4),
          minimumSize: const Size(26, 26),
        ),
        onSelected: (action) => action(),
        itemBuilder: (_) => [
          PopupMenuItem(
            value: () => Clipboard.setData(ClipboardData(text: file.path)),
            child: const Text(FileReference.copyTooltip),
          ),
          if (onOpenExternal != null && editable)
            PopupMenuItem(
              value: () => onOpenExternal!(file.path),
              child: Text('Open in $externalEditorName'),
            ),
          if (onEditFile != null && editable)
            PopupMenuItem(
              value: () => onEditFile!(file.path),
              child: const Text('Quick Edit in CodeFusion'),
            ),
          if (!isStagedSection && onStageWithComment != null)
            PopupMenuItem(
              value: () => onStageWithComment!(paths),
              child: const Text('Stage with Comment'),
            ),
        ],
      ),
    ];
  }

  List<Widget> _fileActions(GitChangedFile file) {
    return [
      CopyIconButton(
        text: file.path,
        tooltip: FileReference.copyTooltip,
        dense: true,
      ),
      if (onOpenExternal != null && file.status != 'D')
        _RowAction(
          tooltip: 'Open in $externalEditorName',
          icon: Icons.open_in_new,
          onPressed: () => onOpenExternal!(file.path),
        ),
      if (onEditFile != null && file.status != 'D')
        _RowAction(
          tooltip: 'Quick Edit in CodeFusion',
          icon: Icons.edit_outlined,
          onPressed: () => onEditFile!(file.path),
        ),
      ..._stageActions(
        paths: [file.path],
        stageTooltip: isStagedSection ? 'Unstage staged file' : 'Stage',
        commentTooltip: 'Stage with Comment',
      ),
    ];
  }

  List<Widget> _stageActions({
    required List<String> paths,
    required String stageTooltip,
    required String commentTooltip,
  }) {
    return [
      _RowAction(
        tooltip: stageTooltip,
        icon: isStagedSection
            ? Icons.remove_circle_outline
            : Icons.add_circle_outline,
        onPressed: () => onToggleStage(paths),
      ),
      if (!isStagedSection && onStageWithComment != null)
        _RowAction(
          tooltip: commentTooltip,
          icon: Icons.add_comment_outlined,
          onPressed: () => onStageWithComment!(paths),
        ),
    ];
  }
}

class _RowAction extends StatelessWidget {
  const _RowAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(4),
      constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
      icon: Icon(icon, size: 15),
      onPressed: onPressed,
    );
  }
}

/// A list whose scrollbar is always shown, so a list taller than its panel
/// visibly has more rows below instead of looking complete.
class _ScrollbarList extends StatefulWidget {
  const _ScrollbarList({required this.itemCount, required this.itemBuilder});

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  State<_ScrollbarList> createState() => _ScrollbarListState();
}

class _ScrollbarListState extends State<_ScrollbarList> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: _controller,
      thumbVisibility: true,
      trackVisibility: true,
      child: ListView.builder(
        controller: _controller,
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: widget.itemCount,
        itemBuilder: widget.itemBuilder,
      ),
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
