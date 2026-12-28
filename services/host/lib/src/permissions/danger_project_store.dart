import 'dart:convert';
import 'dart:io';

/// The projects the user put in danger mode, where requests are approved
/// without asking. Kept in `~/.codefusion/danger_projects.json` so the choice
/// survives Host and app restarts and holds for every connected client; a
/// `null` file keeps it in memory, for tests.
class DangerProjectStore {
  DangerProjectStore(this._file);

  /// Kept in the same folder as [permissions], or in memory without one.
  DangerProjectStore.beside(File? permissions)
    : _file = permissions == null
          ? null
          : File('${permissions.parent.path}/danger_projects.json');

  final File? _file;
  Set<String>? _cache;

  Set<String> _load() {
    final cached = _cache;
    if (cached != null) return cached;
    final ids = <String>{};
    final file = _file;
    if (file != null && file.existsSync()) {
      try {
        final raw = jsonDecode(file.readAsStringSync());
        if (raw is List) ids.addAll(raw.whereType<String>());
      } catch (_) {
        // Unreadable: every project asks again, the safe way to be wrong.
      }
    }
    return _cache = ids;
  }

  List<String> get ids => List.unmodifiable(_load());

  bool contains(String projectId) => _load().contains(projectId);

  /// Turns danger mode on or off for [projectId]. Returns whether that
  /// changed anything. Throws when the choice could not be saved, though it
  /// still holds until the Host stops.
  bool set(String projectId, {required bool enabled}) {
    final ids = _load();
    final changed = enabled ? ids.add(projectId) : ids.remove(projectId);
    final file = _file;
    if (changed && file != null) {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(jsonEncode(ids.toList()));
    }
    return changed;
  }
}
