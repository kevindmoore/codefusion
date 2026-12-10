import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:core/io.dart';

/// Keeps the last 5-hour and weekly limits Claude Code reported, so the
/// usage pop-up can show them between turns and after a Host restart.
/// Claude has no command that reports them outside a reply.
class ClaudeLimitsStore {
  ClaudeLimitsStore({File? file})
    : file =
          file ??
          File(
            PlatformEnv.current.inHome(['.codefusion', 'claude_limits.json']),
          );

  final File file;

  /// The last pending write per file. Handlers (and so stores) are made per
  /// request, so this is shared: each read-modify-write waits for the one
  /// before it instead of overwriting its result.
  static final _pending = <String, Future<void>>{};

  /// Saves the limits in an `agent.usage` payload, if it has any.
  Future<void> record(Map<String, Object?> usage) {
    final previous = _pending[file.path] ?? Future<void>.value();
    final next = previous.then((_) => _record(usage));
    _pending[file.path] = next;
    return next.whenComplete(() {
      if (identical(_pending[file.path], next)) _pending.remove(file.path);
    });
  }

  Future<void> _record(Map<String, Object?> usage) async {
    final snapshot = UsageSnapshot.fromJson(usage);
    if (snapshot.fiveHour == null && snapshot.sevenDay == null) return;
    try {
      final previous = (await read()).snapshot ?? const UsageSnapshot();
      final merged = previous.merge(
        UsageSnapshot(fiveHour: snapshot.fiveHour, sevenDay: snapshot.sevenDay),
      );
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'savedAt': DateTime.now().toUtc().toIso8601String(),
          'usage': merged.toJson(),
        }),
      );
    } catch (_) {
      // Usage is a convenience; never fail a turn over it.
    }
  }

  Future<({UsageSnapshot? snapshot, DateTime? savedAt})> read() async {
    try {
      if (!await file.exists()) return (snapshot: null, savedAt: null);
      final json = jsonDecode(await file.readAsString());
      if (json is! Map) return (snapshot: null, savedAt: null);
      final usage = json['usage'];
      return (
        snapshot: usage is Map
            ? UsageSnapshot.fromJson(usage.cast<String, Object?>())
            : null,
        savedAt: DateTime.tryParse(json['savedAt'] as String? ?? ''),
      );
    } catch (_) {
      return (snapshot: null, savedAt: null);
    }
  }
}
