import 'dart:math' as math;

import 'package:codefusion/app/app_fonts.dart';
import 'package:codefusion/app/app_shortcuts.dart';
import 'package:codefusion/features/conversation/code_block_bubble.dart';
import 'package:codefusion/features/files/file_edit_session.dart';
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
  late final _session = FileEditSession(
    client: widget.client,
    path: widget.absolutePath,
    displayPath: widget.displayPath,
  );
  final _focus = FocusNode();

  /// Opens read-only; Edit switches to editing.
  bool _editing = false;

  void _startEditing() {
    if (_session.file == null) return;
    setState(() => _editing = true);
    _focus.requestFocus();
  }

  /// Cancel while editing: drop the edits and go back to viewing.
  Future<void> _stopEditing() async {
    if (_session.dirty &&
        !await confirmDiscardEdits(context, widget.displayPath)) {
      return;
    }
    if (!mounted) return;
    _session.revert();
    setState(() => _editing = false);
  }

  /// Esc / Close / the back gesture: close, or leave editing first.
  Future<void> _dismiss() => _editing ? _stopEditing() : _close();

  Future<void> _close() async {
    if (_session.dirty &&
        !await confirmDiscardEdits(context, widget.displayPath)) {
      return;
    }
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _save() async {
    if (await saveFileEdits(context, _session) && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  void initState() {
    super.initState();
    _session.addListener(_changed);
    _session.load();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _session.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Read-only, selectable text with a line-number gutter.
  Widget _viewer(ColorScheme scheme) {
    const style = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
      fontSize: 13,
      height: 1.4,
    );
    final text = _session.controller.text;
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 11, color: scheme.onSurfaceVariant);
    final size = MediaQuery.sizeOf(context);
    final narrow = size.width < 600;
    final file = _session.file;
    final error = _session.error;
    final dirty = _session.dirty;
    final saving = _session.saving;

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
              if (dirty)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    '● Unsaved',
                    style: muted.copyWith(color: scheme.tertiary),
                  ),
                ),
              if (file != null && _session.controller.text.isNotEmpty)
                CopyIconButton(
                  text: _session.controller.text,
                  tooltip: 'Copy Contents',
                  icon: Icons.copy_all_outlined,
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
          child: error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(error, textAlign: TextAlign.center),
                  ),
                )
              : file == null
              ? const Center(child: CircularProgressIndicator())
              : _editing
              ? FileEditorField(
                  session: _session,
                  focusNode: _focus,
                  onSave: _save,
                  onEscape: _stopEditing,
                )
              : _viewer(scheme),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
          child: Row(
            children: [
              if (file != null) ...[
                if (_editing) ...[
                  Builder(
                    builder: (context) {
                      // Read once: it scans the text up to the cursor.
                      final cursor = _session.cursor;
                      return Text(
                        'Ln ${cursor.line}, Col ${cursor.column}',
                        style: muted,
                      );
                    },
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
                    onPressed: dirty && !saving ? _save : null,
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
