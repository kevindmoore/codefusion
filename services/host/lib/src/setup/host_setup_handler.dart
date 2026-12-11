import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/setup/setup_checker.dart';
import 'package:codefusion_host/src/setup/setup_installer.dart';
import 'package:core/core.dart';

/// Answers the first-run setup requests: what this computer has installed,
/// installing a missing AI tool with its vendor's installer, and whether the
/// user has finished setup. The finish time is kept in
/// `~/.codefusion/setup.json`; a `null` [stateFile] keeps it in memory
/// (tests).
class HostSetupHandler {
  HostSetupHandler({
    required this.checker,
    required this.stateFile,
    SetupInstaller? installer,
    void Function(String method, Map<String, Object?> payload)? emitEvent,
    HostLog? log,
  }) : installer = installer ?? SetupInstaller(locator: checker.locator),
       _emitEvent = emitEvent ?? ((_, _) {}),
       log = log ?? HostLog.none();

  final SetupChecker checker;
  final SetupInstaller installer;
  final File? stateFile;
  final HostLog log;
  final void Function(String method, Map<String, Object?> payload) _emitEvent;
  DateTime? _completedInMemory;

  static const methods = {
    HostMethods.setupStatus,
    HostMethods.setupComplete,
    HostMethods.setupInstall,
    HostMethods.setupInstallCancel,
  };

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
          'items': [for (final i in items) (await _withInstall(i)).toJson()],
          'completedAt': (await completedAt())?.toIso8601String(),
        };

      case HostMethods.setupComplete:
        final now = DateTime.now().toUtc();
        await _save(now);
        log.info('setup', 'setup finished');
        return {'completedAt': now.toIso8601String()};

      case HostMethods.setupInstall:
        return _install(_toolId(payload));

      case HostMethods.setupInstallCancel:
        return {'cancelled': installer.cancel(_toolId(payload))};
    }
    throw ArgumentError.value(method, 'method', 'Not a setup method');
  }

  static String _toolId(Map<String, Object?> payload) {
    final id = payload['id'];
    if (id is! String || !SetupChecker.tools.any((t) => t.id == id)) {
      throw ArgumentError.value(id, 'id', 'Not a setup tool');
    }
    return id;
  }

  /// [item] with the command that would install it, when it isn't ready
  /// and this computer can.
  Future<SetupItem> _withInstall(SetupItem item) async {
    if (item.state == SetupItemState.ready ||
        !SetupChecker.tools.any((t) => t.id == item.id)) {
      return item;
    }
    final planned = await installer.plan(item.id);
    return planned == null
        ? item
        : item.copyWith(installCommand: planned.recipe.command);
  }

  Future<Map<String, Object?>> _install(String id) async {
    final spec = SetupChecker.tools.firstWhere((t) => t.id == id);
    log.info('setup', 'installing $id');
    final result = await installer.install(
      id,
      (text) => _emitEvent(HostMethods.eventSetupInstallOutput, {
        'id': id,
        'text': text,
      }),
    );
    final item = await _withInstall(await checker.checkTool(spec));
    log.info(
      'setup',
      'install $id ended: exit ${result.exitCode}'
          '${result.cancelled ? ' (cancelled)' : ''}, now ${item.state.name}',
    );
    return {
      'exitCode': result.exitCode,
      'cancelled': result.cancelled,
      'item': item.toJson(),
      'signIn': result.recipe.signIn,
    };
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
