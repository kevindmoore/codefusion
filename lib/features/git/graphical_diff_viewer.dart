import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/conversation/code_block_bubble.dart';
import 'package:codefusion/features/conversation/file_reference.dart';
import 'package:codefusion/features/git/diff_file_strip.dart';
import 'package:codefusion/features/git/diff_line_row.dart';
import 'package:codefusion/features/git/image_diff_view.dart';
import 'package:codefusion/features/git/review_comment_dialog.dart';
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

  /// Asks for a comment on [line], or a new text for [existing].
  Future<void> _promptComment(
    BuildContext context,
    String filePath,
    DiffLine line, {
    ReviewComment? existing,
  }) async {
    final deleted = line.kind == DiffLineKind.delete;
    final number = deleted ? line.oldLineNumber : line.newLineNumber;
    if (number == null) return;
    final text = await ReviewCommentDialog.show(
      context,
      title:
          '${existing == null ? 'Comment on' : 'Edit Comment on'} '
          '${filePath.split('/').last} L$number'
          '${deleted ? ' (deleted)' : ''}',
      line: line,
      initialText: existing?.text ?? '',
    );
    if (text == null || text.isEmpty) return;
    if (existing != null) {
      widget.store.updateReviewComment(existing, text);
    } else {
      widget.store.addReviewComment(
        filePath: filePath,
        lineNumber: number,
        text: text,
        deleted: deleted,
        lineText: line.content,
      );
    }
  }

  Future<void> _sendComments(BuildContext context, List<String> paths) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (widget.store.selectedConversationId.value == null) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Open a conversation to send comments to.'),
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }
    try {
      final sent = await widget.store.sendReviewComments(paths);
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            'Sent $sent comment${sent == 1 ? '' : 's'} to the agent',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text('Could not send comments: $e'),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  /// The comments that belong on [line].
  List<ReviewComment> _commentsOn(DiffLine line, List<ReviewComment> all) => [
    for (final c in all)
      if (c.isOn(newLine: line.newLineNumber, oldLine: line.oldLineNumber)) c,
  ];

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
        // Send covers every listed file, so comments on several files go to
        // the agent as one message.
        final commentPaths = [
          for (final f in changedFiles) f.path,
          if (!changedFiles.any((f) => f.path == filePath)) filePath,
        ];
        final commentCount = widget.store
            .reviewCommentsFor(commentPaths)
            .length;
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
                      if (commentCount > 0)
                        Tooltip(
                          message:
                              'Send every comment on these files to the agent '
                              'as one message',
                          child: FilledButton.tonalIcon(
                            onPressed: () =>
                                _sendComments(context, commentPaths),
                            icon: const Icon(Icons.send, size: 14),
                            label: Text(
                              'Send Comments ($commentCount)',
                              style: const TextStyle(fontSize: 11),
                            ),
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
                          for (final l in hunk.lines)
                            DiffLineRow(
                              filePath: filePath,
                              line: l,
                              comments: _commentsOn(l, comments),
                              sideBySide: _sideBySide,
                              onComment: ({existing}) => _promptComment(
                                context,
                                filePath,
                                l,
                                existing: existing,
                              ),
                              onDeleteComment: widget.store.removeReviewComment,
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
