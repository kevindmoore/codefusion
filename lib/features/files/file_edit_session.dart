import 'dart:math' as math;

import 'package:codefusion/app/app_fonts.dart';
import 'package:flutter/services.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

/// What [FileEditSession.save] did.
enum FileSaveResult {
  saved,

  /// The file changed on disk since it was read; nothing was written.
  conflict,

  /// No edits to save, or a save already running.
  nothing,
}

/// One file open for editing through the Host: the text being edited, what
/// was last read or saved, and saving with the Host's check that nobody (an
/// agent, say) changed the file in between.
class FileEditSession extends ChangeNotifier {
  FileEditSession({
    required this.client,
    required this.path,
    required this.displayPath,
  }) {
    controller.addListener(notifyListeners);
  }

  final HostClient client;

  /// Absolute path on the Host's computer.
  final String path;

  /// How the file is named to the user (relative to the project).
  final String displayPath;

  final controller = TextEditingController();

  EditableFile? _file;
  String _original = '';
  String? _error;
  bool _saving = false;

  /// Set by [dispose]; a read or save still running then ends quietly.
  bool _disposed = false;

  EditableFile? get file => _file;
  String? get error => _error;
  bool get saving => _saving;
  bool get dirty => _file != null && controller.text != _original;

  /// Reads the file, replacing any edits.
  Future<void> load() async {
    if (_disposed) return;
    _file = null;
    _error = null;
    notifyListeners();
    try {
      final file = await client.readFileText(path);
      // Closed while reading: its controller is gone.
      if (_disposed) return;
      if (file.error != null) {
        _error = file.error;
      } else {
        _original = file.content;
        controller.value = TextEditingValue(
          text: file.content,
          selection: const TextSelection.collapsed(offset: 0),
        );
        _file = file;
      }
    } catch (e) {
      if (_disposed) return;
      _error = 'Could not open the file: $e';
    }
    notifyListeners();
  }

  /// Writes the edits. [force] overwrites a file changed on disk. Throws
  /// when the Host cannot write it.
  Future<FileSaveResult> save({bool force = false}) async {
    final file = _file;
    if (_disposed || file == null || _saving || (!dirty && !force)) {
      return FileSaveResult.nothing;
    }
    _saving = true;
    notifyListeners();
    try {
      final text = controller.text;
      final result = await client.writeFileText(
        path,
        text,
        file: file,
        force: force,
      );
      if (result.conflict) return FileSaveResult.conflict;
      if (!result.saved) return FileSaveResult.nothing;
      // Saved, but the editor was closed meanwhile: nothing left to update.
      if (_disposed) return FileSaveResult.saved;
      _original = text;
      _file = (
        content: text,
        modifiedMs: result.modifiedMs,
        crlf: file.crlf,
        error: null,
      );
      return FileSaveResult.saved;
    } finally {
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Drops the edits.
  void revert() => controller.text = _original;

  /// Tab inserts two spaces instead of moving focus out of the editor.
  void insertIndent() {
    final sel = controller.selection;
    if (!sel.isValid) return;
    const indent = '  ';
    controller.value = TextEditingValue(
      text: controller.text.replaceRange(sel.start, sel.end, indent),
      selection: TextSelection.collapsed(offset: sel.start + indent.length),
    );
  }

  ({int line, int column}) get cursor {
    final text = controller.text;
    final offset = math.max(0, controller.selection.baseOffset);
    final before = text.substring(0, math.min(offset, text.length));
    final line = '\n'.allMatches(before).length + 1;
    final column = before.length - (before.lastIndexOf('\n') + 1) + 1;
    return (line: line, column: column);
  }

  @override
  void dispose() {
    _disposed = true;
    controller.dispose();
    super.dispose();
  }
}

/// The editing area: monospace, Tab indents, ⌘S / Ctrl+S saves, Esc leaves.
class FileEditorField extends StatelessWidget {
  const FileEditorField({
    super.key,
    required this.session,
    required this.onSave,
    required this.onEscape,
    this.focusNode,
    this.autofocus = false,
  });

  final FileEditSession session;
  final VoidCallback onSave;
  final VoidCallback onEscape;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.tab): session.insertIndent,
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): onSave,
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): onSave,
        const SingleActivator(LogicalKeyboardKey.escape): onEscape,
      },
      child: Container(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        child: TextField(
          key: const ValueKey('file-editor-field'),
          controller: session.controller,
          focusNode: focusNode,
          autofocus: autofocus,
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
}

/// Asks before throwing away unsaved edits to [displayPath].
Future<bool> confirmDiscardEdits(
  BuildContext context,
  String displayPath,
) async {
  final discard = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Discard changes?'),
      content: Text('Your edits to $displayPath are not saved.'),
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

/// Saves [session], asking what to do when the file changed on disk since
/// it was opened (an agent may have edited it). True when it was saved.
Future<bool> saveFileEdits(
  BuildContext context,
  FileEditSession session,
) async {
  final FileSaveResult result;
  try {
    result = await session.save();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text('Could not save: $e'),
          duration: const Duration(seconds: 4),
        ),
      );
    }
    return false;
  }
  if (result != FileSaveResult.conflict || !context.mounted) {
    return result == FileSaveResult.saved;
  }
  final choice = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('File changed on disk'),
      content: Text(
        '${session.displayPath} was changed after you opened it, '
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
  if (choice == 'overwrite') {
    try {
      return await session.save(force: true) == FileSaveResult.saved;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text('Could not save: $e'),
            duration: const Duration(seconds: 4),
          ),
        );
      }
      return false;
    }
  }
  if (choice == 'reload') await session.load();
  return false;
}
