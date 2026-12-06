import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/setup/setup_checker.dart';
import 'package:core/core.dart';

/// Answers the first-run setup requests: what this Mac has installed, and
/// whether the user has finished setup. The finish time is kept in
/// `~/.codefusion/setup.json`; a `null` [stateFile] keeps it in memory
/// (tests).
class HostSetupHandler {
  HostSetupHandler({
    required this.checker,
    required this.stateFile,
    HostLog? log,
  }) : log = log ?? HostLog.none();

  final SetupChecker checker;
  final File? stateFile;
  final HostLog log;
  DateTime? _completedInMemory;

  static const methods = {HostMethods.setupStatus, HostMethods.setupComplete};

  Future<Map<String, Object?>> handle(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.setupStatus:
        final items = await checker.checkAll();
        final missing = [
          for (final i in items)
            if (i.state != SetupItemState.ready) '${i.id}=${i.state.name}',
        ];
        log.info(
          'setup',
          missing.isEmpty
              ? 'all tools found'
              : 'not ready: ${missing.join(', ')}',
        );
        return {
          'items': [for (final i in items) i.toJson()],
          'completedAt': (await completedAt())?.toIso8601String(),
        };

      case HostMethods.setupComplete:
        final now = DateTime.now().toUtc();
        await _save(now);
        log.info('setup', 'setup finished');
        return {'completedAt': now.toIso8601String()};
    }
    throw ArgumentError.value(method, 'method', 'Not a setup method');
  }

  /// When the user finished setup, or `null` if they haven't yet.
  Future<DateTime?> completedAt() async {
    final f = stateFile;
    if (f == null) return _completedInMemory;
    if (!await f.exists()) return null;
    try {
      final json = jsonDecode(await f.readAsString()) as Map;
      return DateTime.tryParse(json['completedAt'] as String? ?? '');
    } on Object {
      return null;
    }
  }

  Future<void> _save(DateTime at) async {
    final f = stateFile;
    if (f == null) {
      _completedInMemory = at;
      return;
    }
    await f.parent.create(recursive: true);
    await f.writeAsString(
      const JsonEncoder.withIndent('  ')
          .convert({'completedAt': at.toIso8601String()}),
    );
  }
}
