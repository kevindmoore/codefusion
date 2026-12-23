import 'package:core/core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the project last opened, so a restart opens it again.
abstract final class LastProject {
  static const preference = 'lastProjectId';

  /// The saved project id; null when none is saved or there's no store
  /// (tests).
  static Future<String?> load() async {
    try {
      return (await SharedPreferences.getInstance()).getString(preference);
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(String projectId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(preference, projectId);
    } catch (_) {}
  }

  /// The project to open at startup: [savedId] while it still exists and
  /// isn't archived, otherwise [fallback] of the list.
  static Project? pick(
    List<Project> list,
    String? savedId,
    Project? Function(List<Project>) fallback,
  ) {
    for (final p in list) {
      if (p.id == savedId && !p.isArchived) return p;
    }
    return fallback(list);
  }
}
