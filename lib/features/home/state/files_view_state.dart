import 'package:codefusion/features/files/file_edit_session.dart';

/// Where the Files panel was in one project: the open file, the expanded
/// folders, and the file being edited. Kept by the store so leaving the panel
/// and coming back restores it, unsaved edits included.
class FilesViewState {
  String? openFile;
  final Set<String> expandedDirs = {};

  /// Set while a file is open for editing.
  FileEditSession? edit;
}
