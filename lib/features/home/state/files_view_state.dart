/// Where the Files panel was in one project: the open file and the expanded
/// folders. Kept by the store so leaving the panel and coming back restores it.
class FilesViewState {
  String? openFile;
  final Set<String> expandedDirs = {};
}
