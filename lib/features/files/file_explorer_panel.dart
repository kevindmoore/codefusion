import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/app_shortcuts.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/app/platform_info.dart';
import 'package:codefusion/features/conversation/code_block_bubble.dart';
import 'package:codefusion/features/conversation/file_reference.dart';
import 'package:codefusion/features/files/file_edit_session.dart';
import 'package:codefusion/features/files/markdown_file_view.dart';
import 'package:codefusion/features/files/source_text_view.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/macos_bookmark_service.dart';
import 'package:core/core.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

typedef _FsEntry = ({String path, String name, bool isDir});

class FileExplorerPanel extends StatefulWidget {
  const FileExplorerPanel({super.key, required this.store});

  final WorkspaceStore store;

  @override
  State<FileExplorerPanel> createState() => _FileExplorerPanelState();
}

class _FileExplorerPanelState extends State<FileExplorerPanel> {
  static const _compactBreakpoint = 600.0;

  String _query = '';
  String? _lastProjectRoot;

  /// The open file and expanded folders live in the store, so they survive
  /// leaving this panel.
  FilesViewState _view = FilesViewState();
  String? get _selectedFilePath => _view.openFile;
  set _selectedFilePath(String? path) => _view.openFile = path;
  Set<String> get _expandedDirs => _view.expandedDirs;

  String? _accessError;
  List<String> _lines = const [];

  /// [_lines] says why the open file can't be shown, not what is in it.
  bool _readFailed = false;

  /// The line a link pointed at, and a count so that following the same link
  /// again scrolls back to it.
  int? _line;
  int _jump = 0;

  /// A file to scroll the tree to once its folders are listed.
  String? _revealPath;
  final _treeScroll = ScrollController();

  /// Markdown files show rendered unless the user asks for the source.
  bool _showMarkdownSource = false;
  final Map<String, List<_FsEntry>> _dirCache = {};
  final Set<String> _loadingDirs = {};
  final Set<String> _relistAfterLoad = {};

  /// The store's [WorkspaceStore.fileTreeRevision] these listings match.
  int? _seenTreeRevision;
  bool _isCompact = false;
  LocalHistoryEntry? _backEntry;
  ModalRoute<dynamic>? _route;

  bool _disposing = false;

  @override
  void dispose() {
    // Removing the entry runs its onRemove, which must not rebuild a panel
    // that is going away (leaving Files with a file open crashed).
    _disposing = true;
    _removeFileBackEntry();
    _treeScroll.dispose();
    super.dispose();
  }

  void _pushFileBackEntry() {
    if (!_isCompact || _backEntry != null || !mounted) return;
    final route = ModalRoute.of(context);
    if (route == null) return;
    final entry = LocalHistoryEntry(
      onRemove: () {
        _backEntry = null;
        if (!mounted || _disposing || _selectedFilePath == null) return;
        if (_view.edit != null) {
          // Back with the editor open: keep the file on screen and leave
          // editing first, which asks when there are unsaved edits.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _pushFileBackEntry();
            unawaited(_closeSelectedFile());
          });
          return;
        }
        setState(() => _selectedFilePath = null);
      },
    );
    _backEntry = entry;
    _route = route;
    route.addLocalHistoryEntry(entry);
  }

  void _removeFileBackEntry() {
    final entry = _backEntry;
    _backEntry = null;
    if (entry != null) {
      _route?.removeLocalHistoryEntry(entry);
    }
    _route = null;
  }

  /// Back to the file list, leaving editing first (it asks about unsaved
  /// edits, and the file stays open if the user keeps editing).
  Future<void> _closeSelectedFile() async {
    if (!await _finishEditing() || !mounted) return;
    if (_backEntry != null) {
      unawaited(Navigator.of(context).maybePop());
    } else {
      setState(() => _selectedFilePath = null);
    }
  }

  /// Lists every folder shown so far again, after files may have been added
  /// or removed. The old listing stays on screen until the new one arrives.
  void _reloadListedDirs() {
    for (final dir in _dirCache.keys.toList()) {
      unawaited(_loadDir(dir));
    }
  }

  Future<void> _loadDir(String dirPath) async {
    if (_loadingDirs.contains(dirPath)) {
      // A listing already under way may predate the change: list it again
      // once it lands.
      _relistAfterLoad.add(dirPath);
      return;
    }
    _loadingDirs.add(dirPath);
    try {
      if (widget.store.client.isConnected) {
        final entries = await widget.store.client.listDirectory(dirPath);
        if (mounted) {
          setState(() {
            _dirCache[dirPath] = entries;
            _accessError = null;
          });
        }
      } else {
        if (getIt.isRegistered<MacosBookmarkService>()) {
          await getIt<MacosBookmarkService>().ensureAccess(dirPath);
        }
        final local = _readLocalDir(dirPath);
        if (mounted) setState(() => _dirCache[dirPath] = local);
      }
    } catch (e) {
      if (mounted) setState(() => _accessError = e.toString());
    } finally {
      _loadingDirs.remove(dirPath);
      if (_relistAfterLoad.remove(dirPath) && mounted) {
        unawaited(_loadDir(dirPath));
      }
    }
  }

  List<_FsEntry> _readLocalDir(String dirPath) {
    final dir = Directory(dirPath);
    try {
      if (!dir.existsSync()) return const [];
      final entries = <_FsEntry>[];
      for (final entity in dir.listSync(followLinks: false)) {
        final name = FileNames.of(entity.path);
        if (FileNames.hiddenInBrowser(name)) continue;
        entries.add((
          path: entity.path,
          name: name,
          isDir: entity is Directory,
        ));
      }
      entries.sort((a, b) {
        final aDir = a.isDir ? 0 : 1;
        final bDir = b.isDir ? 0 : 1;
        if (aDir != bDir) return aDir.compareTo(bDir);
        return a.path.compareTo(b.path);
      });
      return entries;
    } on FileSystemException catch (e) {
      _accessError = e.message;
      return const [];
    }
  }

  List<_FsEntry> _childrenFor(String dirPath) {
    var entries = _dirCache[dirPath];
    if (entries == null) {
      if (widget.store.client.isConnected) {
        unawaited(_loadDir(dirPath));
        return const [];
      }
      entries = _readLocalDir(dirPath);
      _dirCache[dirPath] = entries;
    }
    if (_query.isEmpty) return entries;
    final q = _query.toLowerCase();
    return entries
        .where((e) => e.isDir || e.name.toLowerCase().contains(q))
        .toList();
  }

  List<Widget> _buildTreeRows(String dirPath, int depth) {
    final rows = <Widget>[];
    for (final e in _childrenFor(dirPath)) {
      final isExpanded = _expandedDirs.contains(e.path);
      rows.add(
        InkWell(
          key: ValueKey(e.path),
          onTap: () {
            if (e.isDir) {
              setState(() {
                if (isExpanded) {
                  _expandedDirs.remove(e.path);
                } else {
                  _expandedDirs.add(e.path);
                  // Listed again even when cached: it may have changed
                  // while closed.
                  unawaited(_loadDir(e.path));
                }
              });
            } else {
              unawaited(_openFile(e.path));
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
                  e.isDir
                      ? (isExpanded ? Icons.expand_more : Icons.chevron_right)
                      : Icons.description_outlined,
                  size: 16,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    e.name,
                    style: const TextStyle(fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (e.isDir && isExpanded) {
        rows.addAll(_buildTreeRows(e.path, depth + 1));
      }
    }
    return rows;
  }

  /// Opens the file a chat link named and unfolds the tree down to it.
  Future<void> _showLinkedFile(String root, String path, int? line) async {
    await _openFile(path, line: line);
    // Still editing another file: the user chose to stay with it.
    if (!mounted || _selectedFilePath != path) return;
    setState(() {
      if (path.startsWith(root)) {
        for (var i = root.length + 1; i < path.length; i++) {
          if (path[i] == '/' || path[i] == r'\') {
            _expandedDirs.add(path.substring(0, i));
          }
        }
      }
      _revealPath = path;
    });
  }

  /// Height of every row in the tree: a line of text and its padding.
  double get _rowHeight => MediaQuery.textScalerOf(context).scale(17) + 8;

  /// Scrolls the tree to [_revealPath] once it is among [rows].
  void _revealIn(List<Widget> rows) {
    final path = _revealPath;
    if (path == null) return;
    final index = rows.indexWhere((r) => r.key == ValueKey(path));
    if (index < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_treeScroll.hasClients) return;
      _revealPath = null;
      final at = _treeScroll.position;
      final top = _rowHeight * index;
      if (top < at.pixels ||
          top > at.pixels + at.viewportDimension - _rowHeight) {
        _treeScroll.jumpTo(
          (top - at.viewportDimension / 3).clamp(0, at.maxScrollExtent),
        );
      }
    });
  }

  /// The file being edited, when it is the one on screen.
  FileEditSession? get _edit {
    final edit = _view.edit;
    return edit != null && edit.path == _selectedFilePath ? edit : null;
  }

  /// [path] relative to the project. Either separator counts: a Windows
  /// Host sends `\` paths to an app on a Mac or phone.
  String _displayPath(String path) {
    final root = widget.store.selectedProject.value?.rootPath;
    if (root == null || root.isEmpty) return path;
    final base = root.endsWith('/') || root.endsWith(r'\')
        ? root.substring(0, root.length - 1)
        : root;
    if (path.length > base.length &&
        path.startsWith(base) &&
        (path[base.length] == '/' || path[base.length] == r'\')) {
      return path.substring(base.length + 1);
    }
    return path;
  }

  Future<void> _startEditing() async {
    final path = _selectedFilePath;
    if (path == null) return;
    final session = FileEditSession(
      client: widget.store.client,
      path: path,
      displayPath: _displayPath(path),
    );
    setState(() => _view.edit = session);
    await session.load();
  }

  Future<void> _saveEdits() async {
    final session = _edit;
    if (session == null) return;
    if (await saveFileEdits(context, session) && mounted) {
      setState(
        () => _lines = const LineSplitter().convert(session.controller.text),
      );
      // The change list and its diff now include the edit.
      unawaited(widget.store.refreshChangedFiles());
    }
  }

  /// Leaves editing, asking first when there are unsaved edits. False when
  /// the user chose to keep editing.
  Future<bool> _finishEditing() async {
    final session = _view.edit;
    if (session == null) return true;
    if (session.dirty &&
        !await confirmDiscardEdits(context, session.displayPath)) {
      return false;
    }
    if (!mounted) return false;
    setState(() => _view.edit = null);
    // After the frame: the editor still listens to it until then.
    WidgetsBinding.instance.addPostFrameCallback((_) => session.dispose());
    return true;
  }

  Future<void> _openFile(String path, {int? line}) async {
    // Another file: the one being edited is left first.
    if (_view.edit != null && _view.edit!.path != path) {
      if (!await _finishEditing()) return;
    }
    try {
      final List<String> lines;
      if (widget.store.client.isConnected) {
        lines = await widget.store.client.readFileLines(path);
      } else {
        final file = File(path);
        if (!file.existsSync()) {
          // A restored file may have been deleted since.
          if (mounted && _selectedFilePath == path) {
            setState(() => _selectedFilePath = null);
          }
          return;
        }
        lines = file.readAsLinesSync();
      }
      if (mounted) {
        setState(() {
          _selectedFilePath = path;
          _lines = lines;
          _readFailed = false;
          _line = line;
          _jump++;
          // The preview has no line numbers to go to.
          if (line != null) _showMarkdownSource = true;
        });
        _pushFileBackEntry();
      }
    } catch (e) {
      // A link may point at a folder or a missing file; the Host reports
      // those as request errors, not FileSystemExceptions.
      if (mounted) {
        setState(() {
          _selectedFilePath = path;
          _lines = [
            'Cannot read file: ${e is FileSystemException ? e.message : e}',
          ];
          _readFailed = true;
        });
        _pushFileBackEntry();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final project = widget.store.selectedProject.value;
        if (project == null) {
          return const Center(child: Text('Select a project to browse files.'));
        }
        if (_lastProjectRoot != project.rootPath) {
          _lastProjectRoot = project.rootPath;
          _removeFileBackEntry();
          _view = widget.store.filesViewFor(project.rootPath);
          _lines = const [];
          _accessError = null;
          _dirCache.clear();
          // Reopen the file that was open when the panel was last shown.
          final reopen = _selectedFilePath;
          if (reopen != null && widget.store.fileToShow.value == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _selectedFilePath == reopen) {
                unawaited(_openFile(reopen));
              }
            });
          }
        }
        final show = widget.store.fileToShow.value;
        if (show != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || widget.store.fileToShow.value != show) return;
            widget.store.fileToShow.value = null;
            unawaited(_showLinkedFile(project.rootPath, show.path, show.line));
          });
        }
        // Files were added or removed somewhere: list the open folders again.
        final treeRevision = widget.store.fileTreeRevision.value;
        if (_seenTreeRevision != treeRevision) {
          final first = _seenTreeRevision == null;
          _seenTreeRevision = treeRevision;
          if (!first) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _reloadListedDirs();
            });
          }
        }
        final treeRows = _buildTreeRows(project.rootPath, 0);
        _revealIn(treeRows);

        return LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < _compactBreakpoint;
            _isCompact = compact;

            final treePane = Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: Row(
                    children: [
                      Expanded(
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
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Refresh Files',
                        icon: const Icon(Icons.refresh, size: 18),
                        onPressed: () {
                          setState(() {
                            _dirCache.clear();
                            _accessError = null;
                          });
                        },
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: treeRows.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              _accessError != null
                                  ? 'Cannot list ${project.rootPath}: $_accessError'
                                  : (_loadingDirs.contains(project.rootPath)
                                        ? 'Loading...'
                                        : 'No files found.'),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        )
                      : ListView(
                          controller: _treeScroll,
                          // A new builder each time makes the list measure itself
                          // again; without it, rows added below the visible ones
                          // were not counted and _revealIn could not reach them.
                          itemExtentBuilder: (i, _) =>
                              i < treeRows.length ? _rowHeight : null,
                          children: treeRows,
                        ),
                ),
              ],
            );

            final isMarkdown =
                _selectedFilePath != null &&
                MarkdownFileView.isMarkdownPath(_selectedFilePath!);
            final edit = _edit;
            final viewerPane = _selectedFilePath == null
                ? const Center(child: Text('Select a file to view source.'))
                : ListenableBuilder(
                    listenable: edit ?? const _NoChanges(),
                    builder: (context, _) => _viewer(compact, isMarkdown, edit),
                  );

            if (compact) {
              return _selectedFilePath == null ? treePane : viewerPane;
            }
            return Row(
              children: [
                SizedBox(width: 240, child: treePane),
                const VerticalDivider(width: 1),
                Expanded(child: viewerPane),
              ],
            );
          },
        );
      },
    );
  }

  /// The open file's header and contents: rendered Markdown, the source, or
  /// the editor.
  Widget _viewer(bool compact, bool isMarkdown, FileEditSession? edit) {
    // What is on screen, unsaved edits included.
    final contents = edit?.file != null
        ? edit!.controller.text
        : _readFailed
        ? ''
        : _lines.join('\n');
    final scheme = Theme.of(context).colorScheme;
    final editing = edit != null;
    final dirty = edit?.dirty ?? false;
    final saving = edit?.saving ?? false;
    final Widget body;
    if (edit == null) {
      body = isMarkdown && !_showMarkdownSource
          ? MarkdownFileView(
              filePath: _selectedFilePath!,
              text: _lines.join('\n'),
              onOpenFile: (path) => unawaited(_openFile(path)),
            )
          : SourceTextView(
              filePath: _selectedFilePath!,
              lines: _lines,
              line: _line,
              jump: _jump,
            );
    } else if (edit.error != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(edit.error!, textAlign: TextAlign.center),
        ),
      );
    } else if (edit.file == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = FileEditorField(
        session: edit,
        autofocus: true,
        onSave: () => unawaited(_saveEdits()),
        onEscape: () => unawaited(_finishEditing()),
      );
    }
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          child: Row(
            children: [
              if (compact)
                IconButton(
                  tooltip: 'Back to files',
                  icon: const Icon(Icons.arrow_back, size: 18),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => unawaited(_closeSelectedFile()),
                ),
              Expanded(
                child: SelectableText(
                  _selectedFilePath!,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontFamilyFallback: monoFallback,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                ),
              ),
              if (dirty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '● Unsaved',
                    style: TextStyle(fontSize: 11, color: scheme.tertiary),
                  ),
                ),
              if (dirty)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Tooltip(
                    message: 'Save (${AppShortcuts.hint('S')})',
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: saving ? null : () => unawaited(_saveEdits()),
                      icon: saving
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined, size: 16),
                      label: const Text('Save'),
                    ),
                  ),
                ),
              if (editing)
                IconButton(
                  tooltip: 'Stop Editing',
                  icon: const Icon(Icons.edit_off_outlined, size: 16),
                  onPressed: () => unawaited(_finishEditing()),
                )
              else if (widget.store.client.isConnected)
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  onPressed: () => unawaited(_startEditing()),
                ),
              if (isMarkdown && !editing)
                IconButton(
                  tooltip: _showMarkdownSource ? 'Show Preview' : 'Show Source',
                  icon: Icon(
                    _showMarkdownSource ? Icons.article_outlined : Icons.code,
                    size: 16,
                  ),
                  onPressed: () => setState(
                    () => _showMarkdownSource = !_showMarkdownSource,
                  ),
                ),
              if (contents.isNotEmpty)
                CopyIconButton(
                  text: contents,
                  tooltip: 'Copy Contents',
                  icon: Icons.copy_all_outlined,
                ),
              CopyIconButton(
                text: _selectedFilePath!,
                tooltip: FileReference.copyTooltip,
              ),
              if (!PlatformInfo.isMobile)
                IconButton(
                  tooltip: 'Open in ${widget.store.externalEditorName}',
                  icon: const Icon(Icons.open_in_new, size: 16),
                  onPressed: () => widget.store.openInExternalEditor(
                    _selectedFilePath!,
                    line: _line,
                  ),
                ),
            ],
          ),
        ),
        Expanded(child: body),
      ],
    );
  }
}

/// Stands in for a [FileEditSession] when no file is being edited.
class _NoChanges implements Listenable {
  const _NoChanges();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
