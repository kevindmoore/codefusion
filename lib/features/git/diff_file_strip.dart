import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/app_theme.dart';
import 'package:core/core.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Horizontal strip of all changed files displayed at the top of
/// [GraphicalDiffViewer] with Prev/Next stepping, a quick-jump file menu,
/// and horizontal wheel scrolling for large change sets.
class DiffFileStrip extends StatefulWidget {
  const DiffFileStrip({
    super.key,
    required this.files,
    required this.selectedPath,
    required this.onSelectFile,
  });

  final List<GitChangedFile> files;
  final String selectedPath;
  final ValueChanged<String> onSelectFile;

  @override
  State<DiffFileStrip> createState() => _DiffFileStripState();
}

class _DiffFileStripState extends State<DiffFileStrip> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _itemKeys = {};

  @override
  void didUpdateWidget(covariant DiffFileStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedPath != widget.selectedPath) {
      _scrollSelectedIntoView();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollSelectedIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _itemKeys[widget.selectedPath]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.5,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_scrollController.hasClients) return;
    final delta = event.scrollDelta.dx != 0
        ? event.scrollDelta.dx
        : event.scrollDelta.dy;
    final max = _scrollController.position.maxScrollExtent;
    final target = (_scrollController.offset + delta).clamp(0.0, max);
    _scrollController.jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cf = context.cfColors;
    final files = widget.files;
    final selectedIdx = files.indexWhere((f) => f.path == widget.selectedPath);
    final hasPrev = selectedIdx > 0;
    final hasNext = selectedIdx >= 0 && selectedIdx < files.length - 1;

    return Container(
      height: 36,
      width: double.infinity,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Previous Changed File',
            icon: const Icon(Icons.chevron_left, size: 16),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 26, height: 26),
            onPressed: hasPrev
                ? () => widget.onSelectFile(files[selectedIdx - 1].path)
                : null,
          ),
          IconButton(
            tooltip: 'Next Changed File',
            icon: const Icon(Icons.chevron_right, size: 16),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 26, height: 26),
            onPressed: hasNext
                ? () => widget.onSelectFile(files[selectedIdx + 1].path)
                : null,
          ),
          PopupMenuButton<String>(
            tooltip: 'Jump to Changed File',
            initialValue: widget.selectedPath,
            onSelected: widget.onSelectFile,
            itemBuilder: (_) => [
              for (final f in files)
                PopupMenuItem<String>(
                  value: f.path,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          f.path,
                          style: TextStyle(
                            fontSize: 12,
                            fontFamily: 'monospace',
                            fontFamilyFallback: monoFallback,
                            fontWeight: f.path == widget.selectedPath
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '+${f.additions}',
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          fontFamilyFallback: monoFallback,
                          color: cf.added,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '-${f.deletions}',
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          fontFamilyFallback: monoFallback,
                          color: cf.removed,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${selectedIdx >= 0 ? selectedIdx + 1 : 0} / ${files.length}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      fontFamilyFallback: monoFallback,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.arrow_drop_down, size: 15),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
          VerticalDivider(width: 1, color: scheme.outlineVariant),
          Expanded(
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: const {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                },
              ),
              child: Scrollbar(
                controller: _scrollController,
                thumbVisibility: true,
                thickness: 3,
                radius: const Radius.circular(2),
                child: Listener(
                  onPointerSignal: _handlePointerSignal,
                  child: ListView.separated(
                    controller: _scrollController,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                    itemCount: files.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, index) {
                      final file = files[index];
                      final isSelected = file.path == widget.selectedPath;
                      final name = file.path.split('/').last;
                      final key = _itemKeys.putIfAbsent(
                        file.path,
                        GlobalKey.new,
                      );
                      return Tooltip(
                        key: key,
                        message: file.path,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => widget.onSelectFile(file.path),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? scheme.primaryContainer
                                  : scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isSelected
                                    ? scheme.primary
                                    : scheme.outlineVariant,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  name,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontFamily: 'monospace',
                                    fontFamilyFallback: monoFallback,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                    color: isSelected
                                        ? scheme.onPrimaryContainer
                                        : scheme.onSurface,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '+${file.additions}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontFamily: 'monospace',
                                    fontFamilyFallback: monoFallback,
                                    color: cf.added,
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '-${file.deletions}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontFamily: 'monospace',
                                    fontFamilyFallback: monoFallback,
                                    color: cf.removed,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
