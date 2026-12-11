import 'dart:math' as math;

import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/app_shortcuts.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:flutter/services.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

/// Opens [relativePath] (inside the project folder the changed-files list
/// shows) in a simple text editor. Returns true when it was saved.
Future<bool> showFileEditor(
  BuildContext context,
  WorkspaceStore store,
  String relativePath,
) async {
  final dir =
      store.activeBaseline.value?.executionDir ??
      store.selectedProject.value?.rootPath;
  if (dir == null) return false;
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => FileEditorDialog(
      client: store.client,
      absolutePath: '$dir/$relativePath',
      displayPath: relativePath,
    ),
  );
  if (saved == true) {
    // The diff and +/- counts now include the edit.
    await store.refreshChangedFiles();
    if (store.selectedChangedFilePath.value == relativePath) {
      await store.selectChangedFile(relativePath);
    }
  }
  return saved == true;
}

class FileEditorDialog extends StatefulWidget {
  const FileEditorDialog({
    super.key,
    required this.client,
    required this.absolutePath,
    required this.displayPath,
  });

  final HostClient client;
  final String absolutePath;
  final String displayPath;

  @override
  State<FileEditorDialog> createState() => _FileEditorDialogState();
}

class _FileEditorDialogState extends State<FileEditorDialog> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  EditableFile? _file;
  String? _error;
  String _original = '';
  bool _saving = false;

  /// Opens read-only; Edit switches to editing.
  bool _editing = false;

  bool get _dirty => _file != null && _controller.text != _original;

  void _startEditing() {
    if (_file == null) return;
    setState(() => _editing = true);
    _focus.requestFocus();
  }

  /// Cancel while editing: drop the edits and go back to viewing.
  Future<void> _stopEditing() async {
    if (_dirty && !await _confirmDiscard()) return;
    if (!mounted) return;
    _controller.text = _original;
    setState(() => _editing = false);
  }

  /// Esc / Close / the back gesture: close, or leave editing first.
  Future<void> _dismiss() => _editing ? _stopEditing() : _close();

  Future<void> _close() async {
    if (_dirty && !await _confirmDiscard()) return;
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _file = null;
      _error = null;
    });
    try {
      final file = await widget.client.readFileText(widget.absolutePath);
      if (!mounted) return;
      if (file.error != null) {
        setState(() => _error = file.error);
        return;
      }
      _original = file.content;
      _controller.text = file.content;
      _controller.selection = const TextSelection.collapsed(offset: 0);
      setState(() => _file = file);
      if (_editing) _focus.requestFocus();
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not open the file: $e');
    }
  }

  Future<void> _save({bool force = false}) async {
    final file = _file;
    if (file == null || _saving || (!_dirty && !force)) return;
    setState(() => _saving = true);
    try {
      final result = await widget.client.writeFileText(
        widget.absolutePath,
        _controller.text,
        file: file,
        force: force,
      );
      if (!mounted) return;
      if (result.saved) {
        Navigator.of(context).pop(true);
        return;
      }
      if (result.conflict) {
        // Stop the spinner while the user decides.
        setState(() => _saving = false);
        await _resolveConflict();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text('Could not save: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// The file changed on disk while it was open (an agent may have edited
  /// it). The user picks: overwrite it, reload theirs, or keep editing.
  Future<void> _resolveConflict() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('File changed on disk'),
        content: Text(
          '${widget.displayPath} was changed after you opened it, '
          'possibly by an agent. Saving now would replace those changes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'keep'),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'reload'),
            child: const Text('Discard mine & reload'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'overwrite'),
            child: const Text('Overwrite'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == 'overwrite') {
      await _save(force: true);
    } else if (choice == 'reload') {
      await _load();
    }
  }

  Future<bool> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard changes?'),
        content: Text('Your edits to ${widget.displayPath} are not saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard == true;
  }

  /// Read-only, selectable text with a line-number gutter.
  Widget _viewer(ColorScheme scheme) {
    const style = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
      fontSize: 13,
      height: 1.4,
    );
    final text = _controller.text;
    final lines = text.split('\n');
    if (lines.length > 1 && text.endsWith('\n')) lines.removeLast();
    final gutter = [for (var i = 1; i <= lines.length; i++) '$i'].join('\n');
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _close},
      child: Focus(
        autofocus: true,
        child: Container(
          key: const ValueKey('file-viewer'),
          color: scheme.surfaceContainerLowest,
          child: Scrollbar(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      gutter,
                      textAlign: TextAlign.right,
                      style: style.copyWith(color: scheme.outline),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SelectableText(text, style: style),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Tab inserts two spaces instead of moving focus out of the editor.
  void _insertIndent() {
    final sel = _controller.selection;
    if (!sel.isValid) return;
    const indent = '  ';
    final text = _controller.text.replaceRange(sel.start, sel.end, indent);
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: sel.start + indent.length),
    );
  }

  ({int line, int column}) get _cursor {
    final offset = math.max(0, _controller.selection.baseOffset);
    final before = _controller.text.substring(
      0,
      math.min(offset, _controller.text.length),
    );
    final line = '\n'.allMatches(before).length + 1;
    final column = before.length - (before.lastIndexOf('\n') + 1) + 1;
    return (line: line, column: column);
  }

  Widget _editor(ColorScheme scheme) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.tab): _insertIndent,
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): _save,
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _save,
        const SingleActivator(LogicalKeyboardKey.escape): _stopEditing,
      },
      child: Container(
        color: scheme.surfaceContainerLowest,
        child: TextField(
          key: const ValueKey('file-editor-field'),
          controller: _controller,
          focusNode: _focus,
          maxLines: null,
          expands: true,
          keyboardType: TextInputType.multiline,
          textAlignVertical: TextAlignVertical.top,
          autocorrect: false,
          enableSuggestions: false,
          smartQuotesType: SmartQuotesType.disabled,
          smartDashesType: SmartDashesType.disabled,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontFamilyFallback: monoFallback,
            fontSize: 13,
            height: 1.4,
          ),
          decoration: const InputDecoration(
            border: InputBorder.none,
            contentPadding: EdgeInsets.all(12),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 11, color: scheme.onSurfaceVariant);
    final size = MediaQuery.sizeOf(context);
    final narrow = size.width < 600;
    final file = _file;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
          child: Row(
            children: [
              Icon(
                _editing ? Icons.edit_note : Icons.visibility_outlined,
                size: 20,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.displayPath,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontFamilyFallback: monoFallback,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_dirty)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    '● Unsaved',
                    style: muted.copyWith(color: scheme.tertiary),
                  ),
                ),
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close, size: 18),
                onPressed: _close,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                )
              : file == null
              ? const Center(child: CircularProgressIndicator())
              : _editing
              ? _editor(scheme)
              : _viewer(scheme),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
          child: Row(
            children: [
              if (file != null) ...[
                if (_editing) ...[
                  Text(
                    'Ln ${_cursor.line}, Col ${_cursor.column}',
                    style: muted,
                  ),
                  const SizedBox(width: 12),
                ],
                Text(file.crlf ? 'CRLF' : 'LF', style: muted),
              ],
              const Spacer(),
              if (!_editing) ...[
                TextButton(onPressed: _close, child: const Text('Close')),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: file == null ? null : _startEditing,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit'),
                ),
              ] else ...[
                TextButton(
                  onPressed: _stopEditing,
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Save (${AppShortcuts.hint('S')})',
                  child: FilledButton.icon(
                    onPressed: _dirty && !_saving ? _save : null,
                    icon: _saving
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined, size: 16),
                    label: const Text('Save'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _dismiss();
      },
      child: narrow
          ? Dialog.fullscreen(child: SafeArea(child: body))
          : Dialog(
              insetPadding: const EdgeInsets.all(32),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                width: math.min(1000, size.width * 0.9),
                height: size.height * 0.85,
                child: body,
              ),
            ),
    );
  }
}
