part of 'turn_attribution.dart';

/// One running turn's hold on its folder, from [FolderTurns.begin].
class TurnClaim {
  TurnClaim._(this._owner, this.folder);

  final FolderTurns _owner;
  final String folder;

  /// Another turn ran in the same folder at some point during this one.
  bool overlapped = false;

  /// Paths (relative to [folder]) this turn's edit tool calls named.
  final edited = <String>{};

  void end() => _owner._end(this);

  /// Records the file an edit-type tool call targets, if any.
  void noteToolCall(String? toolName, String? toolInput) {
    edited.addAll(editedPaths(toolName, toolInput, folder));
  }

  /// This turn's files out of [windowFiles], everything that changed in the
  /// folder while it ran.
  List<GitChangedFile> attribute(List<GitChangedFile> windowFiles) => overlapped
      ? [
          for (final f in windowFiles)
            if (edited.contains(f.path)) f,
        ]
      : windowFiles;
}
