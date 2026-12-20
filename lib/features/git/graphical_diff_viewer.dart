import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/conversation/code_block_bubble.dart';
import 'package:codefusion/features/conversation/file_reference.dart';
import 'package:codefusion/features/git/diff_file_strip.dart';
import 'package:codefusion/features/git/image_diff_view.dart';
import 'package:codefusion/features/git/syntax_highlighter.dart';
import 'package:codefusion/features/home/state/workspace_message_queue.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class GraphicalDiffViewer extends StatefulWidget {
  const GraphicalDiffViewer({super.key, required this.store});

  final WorkspaceStore store;

  @override
  State<GraphicalDiffViewer> createState() => _GraphicalDiffViewerState();
}

class _GraphicalDiffViewerState extends State<GraphicalDiffViewer> {
  bool _sideBySide = false;
  final Set<int> _collapsedHunks = {};

  Future<void> _promptComment(
    BuildContext context,
    String filePath,
    int line,
  ) async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text('Review Comment ($filePath:$line)'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Enter review comment...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (text != null && text.isNotEmpty) {
      widget.store.addReviewComment(
        filePath: filePath,
        lineNumber: line,
        text: text,
      );
    }
  }

  Future<void> _stageHunk(
    BuildContext context,
    String filePath,
    DiffHunk hunk,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await widget.store.stageHunk(filePath, hunk);
      messenger?.showSnackBar(
        SnackBar(
          content: Text('Staged section in ${filePath.split('/').last}'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      messenger?.showSnackBar(
        SnackBar(content: Text('Failed to stage section: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final filePath = widget.store.selectedChangedFilePath.value;
        if (filePath == null) {
          final baseline = widget.store.activeBaseline.value;
          return Center(
            child: Text(
              baseline == null
                  ? 'Select a Git project or click Review Changes to inspect diffs.'
                  : 'No uncommitted changes on ${baseline.branch}.',
            ),
          );
        }

        final hunks =
            widget.store.hunksByFile.value[filePath] ?? const <DiffHunk>[];
        final isReviewed = widget.store.reviewedFilePaths.value.contains(
          filePath,
        );
        final comments =
            widget.store.reviewCommentsByFile.value[filePath] ??
            const <ReviewComment>[];

        // A turn review lists only that turn's files, here as in the Changed
        // Files panel.
        final turnFilter = widget.store.turnFileFilter.value;
        final changedFiles = [
          for (final f in widget.store.changedFiles.value)
            if (turnFilter == null || turnFilter.contains(f.path)) f,
        ];
        return Column(
          children: [
            if (changedFiles.length > 1)
              DiffFileStrip(
                files: changedFiles,
                selectedPath: filePath,
                onSelectFile: widget.store.selectChangedFile,
              ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SelectableText(
                    filePath,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontFamilyFallback: monoFallback,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      CopyIconButton(
                        text: filePath,
                        tooltip: FileReference.copyTooltip,
                      ),
                      if (!PlatformInfo.isMobile)
                        IconButton(
                          tooltip: 'Open in ${widget.store.externalEditorName}',
                          icon: const Icon(Icons.open_in_new, size: 16),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => widget.store.openInExternalEditor(
                            filePath,
                            line: hunks.isNotEmpty ? hunks.first.newStart : 1,
                          ),
                        ),
                      if (comments.isNotEmpty)
                        FilledButton.tonalIcon(
                          onPressed: () {
                            final cid =
                                widget.store.selectedConversationId.value;
                            if (cid == null) return;
                            final summary = comments
                                .map(
                                  (c) =>
                                      '- $filePath:${c.lineNumber}: ${c.text}',
                                )
                                .join('\n');
                            // Waits for a running turn; never stops it.
                            widget.store.queueMessage(
                              cid,
                              'Please address these review comments:\n$summary',
                            );
                          },
                          icon: const Icon(Icons.send, size: 14),
                          label: Text(
                            'Send (${comments.length})',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      FilterChip(
                        label: Text(
                          isReviewed ? 'Reviewed' : 'Mark Reviewed',
                          style: const TextStyle(fontSize: 11),
                        ),
                        visualDensity: VisualDensity.compact,
                        selected: isReviewed,
                        onSelected: (_) =>
                            widget.store.toggleFileReviewed(filePath),
                      ),
                      SegmentedButton<bool>(
                        style: ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          textStyle: WidgetStateProperty.all(
                            const TextStyle(fontSize: 11),
                          ),
                        ),
                        segments: const [
                          ButtonSegment(value: false, label: Text('Inline')),
                          ButtonSegment(
                            value: true,
                            label: Text('Side-by-Side'),
                          ),
                        ],
                        selected: {_sideBySide},
                        onSelectionChanged: (s) =>
                            setState(() => _sideBySide = s.first),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (ImageDiffView.isImagePath(filePath))
              Expanded(
                child: ImageDiffView(
                  key: ValueKey('image-$filePath'),
                  store: widget.store,
                  filePath: filePath,
                  revision: widget.store.diffRevision.value,
                ),
              )
            else if (hunks.isEmpty)
              const Expanded(
                child: Center(
                  child: Text('No diff hunks available for this file.'),
                ),
              )
            else
              Expanded(
                child: ListView.builder(
                  itemCount: hunks.length,
                  itemBuilder: (context, hunkIdx) {
                    final hunk = hunks[hunkIdx];
                    final isCollapsed = _collapsedHunks.contains(hunkIdx);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InkWell(
                          onTap: () => setState(() {
                            if (isCollapsed) {
                              _collapsedHunks.remove(hunkIdx);
                            } else {
                              _collapsedHunks.add(hunkIdx);
                            }
                          }),
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerLowest,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isCollapsed
                                      ? Icons.chevron_right
                                      : Icons.expand_more,
                                  size: 14,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    hunk.header,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontFamilyFallback: monoFallback,
                                      fontSize: 11,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  onPressed: () =>
                                      _stageHunk(context, filePath, hunk),
                                  icon: const Icon(Icons.add_task, size: 14),
                                  label: const Text(
                                    'Stage Section',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (!isCollapsed)
                          if (_sideBySide)
                            ...hunk.lines.map(
                              (l) => _buildSideBySideRow(
                                context,
                                filePath,
                                l,
                                comments,
                              ),
                            )
                          else
                            ...hunk.lines.map(
                              (l) => _buildInlineRow(
                                context,
                                filePath,
                                l,
                                comments,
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

  Widget _buildInlineRow(
    BuildContext context,
    String filePath,
    DiffLine line,
    List<ReviewComment> comments,
  ) {
    final bg = switch (line.kind) {
      DiffLineKind.add => context.cfColors.addedTint,
      DiffLineKind.delete => context.cfColors.removedTint,
      DiffLineKind.context => Colors.transparent,
    };
    final prefix = switch (line.kind) {
      DiffLineKind.add => '+',
      DiffLineKind.delete => '-',
      DiffLineKind.context => ' ',
    };
    final gutterStyle = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
      fontSize: 11,
      color: Theme.of(context).colorScheme.outline,
    );
    final targetLine = line.newLineNumber ?? line.oldLineNumber;
    final lineComments = targetLine == null
        ? const <ReviewComment>[]
        : comments.where((c) => c.lineNumber == targetLine).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: targetLine == null
              ? null
              : () => _promptComment(context, filePath, targetLine),
          child: Container(
            color: bg,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            child: Row(
              children: [
                SizedBox(
                  width: 36,
                  child: Text(
                    line.oldLineNumber?.toString() ?? '',
                    style: gutterStyle,
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: Text(
                    line.newLineNumber?.toString() ?? '',
                    style: gutterStyle,
                  ),
                ),
                Text(
                  prefix,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontFamilyFallback: monoFallback,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SelectableText.rich(
                      CodeSyntaxHighlighter.instance.highlightLine(
                        line.content,
                        filePath: filePath,
                        isDark: Theme.of(context).brightness == Brightness.dark,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        for (final c in lineComments)
          Container(
            margin: const EdgeInsets.only(
              left: 72,
              right: 12,
              top: 2,
              bottom: 2,
            ),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'Comment (L${c.lineNumber}): ${c.text}',
              style: const TextStyle(fontSize: 11),
            ),
          ),
      ],
    );
  }

  Widget _buildSideBySideRow(
    BuildContext context,
    String filePath,
    DiffLine line,
    List<ReviewComment> comments,
  ) {
    final isDel = line.kind == DiffLineKind.delete;
    final isAdd = line.kind == DiffLineKind.add;
    final targetLine = line.newLineNumber ?? line.oldLineNumber;
    final lineComments = targetLine == null
        ? const <ReviewComment>[]
        : comments.where((c) => c.lineNumber == targetLine).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                color: isDel
                    ? context.cfColors.removedTint
                    : Colors.transparent,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                child: Text(
                  isAdd ? '' : '${line.oldLineNumber ?? ''}  ${line.content}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontFamilyFallback: monoFallback,
                    fontSize: 12,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Container(
                color: isAdd ? context.cfColors.addedTint : Colors.transparent,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                child: Text(
                  isDel ? '' : '${line.newLineNumber ?? ''}  ${line.content}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontFamilyFallback: monoFallback,
                    fontSize: 12,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        for (final c in lineComments)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'Comment (L${c.lineNumber}): ${c.text}',
              style: const TextStyle(fontSize: 11),
            ),
          ),
      ],
    );
  }
}
