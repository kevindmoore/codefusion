part of 'turn_attribution.dart';

/// One running turn's hold on its folder, from [FolderTurns.begin].
class TurnClaim {
  TurnClaim._(this._owner, this.folder);

  final FolderTurns _owner;
  final String folder;

  /// Turns that ran in the same folder at some point during this one.
  final _peers = <TurnClaim>{};

  /// Another turn ran in the same folder at some point during this one.
  bool get overlapped => _peers.isNotEmpty;

  /// Paths (relative to [folder]) this turn's edit tool calls named.
  final edited = <String>{};

  void end() => _owner._end(this);

  /// Records the file an edit-type tool call targets, if any.
  void noteToolCall(String? toolName, String? toolInput) {
    edited.addAll(editedPaths(toolName, toolInput, folder));
  }

  /// This turn's files out of [windowFiles], everything that changed in the
  /// folder while it ran: all of them, less those another overlapping turn's
  /// edit calls named and this one's didn't. A file changed by a shell
  /// command names no owner, so it stays: better shown in two chats than in
  /// none.
  List<GitChangedFile> attribute(List<GitChangedFile> windowFiles) => [
    for (final f in windowFiles)
      if (edited.contains(f.path) ||
          !_peers.any((p) => p.edited.contains(f.path)))
        f,
  ];
}
