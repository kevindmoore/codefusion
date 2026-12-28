import 'dart:convert';
import 'dart:io';

/// The files each conversation's last turn changed, kept across Host and app
/// restarts so the "Changed Files on This Turn" card and Review's scoping do
/// not vanish when either one restarts.
///
/// Stored as one small JSON file (`~/.codefusion/turn_files.json`); a `null`
/// file keeps it in memory, for tests.
class TurnFilesStore {
  TurnFilesStore(this._file);

  final File? _file;
  Map<String, List<Map<String, Object?>>>? _cache;

  Map<String, List<Map<String, Object?>>> _load() {
    final cached = _cache;
    if (cached != null) return cached;
    final loaded = <String, List<Map<String, Object?>>>{};
    final file = _file;
    if (file != null && file.existsSync()) {
      try {
        final raw = jsonDecode(file.readAsStringSync());
        if (raw is Map) {
          for (final e in raw.entries) {
            if (e.value is List) {
              loaded['${e.key}'] = [
                for (final f in e.value as List)
                  if (f is Map) f.cast<String, Object?>(),
              ];
            }
          }
        }
      } catch (_) {
        // Unreadable: start over; the next turn writes it again.
      }
    }
    return _cache = loaded;
  }

  /// The last turn's files for [conversationId], or null if none is kept.
  /// An empty list means the turn changed no files.
  List<Map<String, Object?>>? get(String conversationId) =>
      _load()[conversationId];

  void set(String conversationId, List<Map<String, Object?>> files) {
    _load()[conversationId] = files;
    _save();
  }

  void remove(String conversationId) {
    if (_load().remove(conversationId) != null) _save();
  }

  /// The conversations with a kept list that names files.
  Map<String, List<Map<String, Object?>>> get nonEmpty => {
    for (final e in _load().entries)
      if (e.value.isNotEmpty) e.key: e.value,
  };

  void _save() {
    final file = _file;
    if (file == null) return;
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(jsonEncode(_load()));
    } catch (_) {
      // Losing this only means the card is gone after a restart.
    }
  }
}
