import 'package:codefusion_host/src/terminals/terminal_manager.dart';
import 'package:core/core.dart';
import 'package:persistence/persistence.dart';

/// Answers the Terminal panel's requests. A shell always starts in its
/// project's saved root folder; the app cannot pick another directory.
class HostTerminalHandler {
  HostTerminalHandler({required this.db, required this.terminals});

  final CodeFusionDatabase db;
  final TerminalManager terminals;

  static const methods = {
    HostMethods.terminalOpen,
    HostMethods.terminalInput,
    HostMethods.terminalResize,
    HostMethods.terminalClose,
    HostMethods.terminalClear,
    HostMethods.terminalList,
  };

  Future<Map<String, Object?>> handle(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.terminalOpen:
        final projectId = payload['projectId'] as String;
        final project = (await db.listProjects())
            .where((p) => p.id == projectId)
            .firstOrNull;
        if (project == null) {
          throw ArgumentError.value(projectId, 'projectId', 'Unknown project');
        }
        final info = await terminals.open(
          projectId: projectId,
          workingDirectory: project.rootPath,
          cols: (payload['cols'] as int?) ?? 80,
          rows: (payload['rows'] as int?) ?? 24,
        );
        return {'terminal': info.toJson()};

      case HostMethods.terminalInput:
        terminals.input(
          payload['terminalId'] as String,
          payload['data'] as String,
        );
        return {'ok': true};

      case HostMethods.terminalResize:
        await terminals.resize(
          payload['terminalId'] as String,
          payload['cols'] as int,
          payload['rows'] as int,
        );
        return {'ok': true};

      case HostMethods.terminalClose:
        await terminals.close(payload['terminalId'] as String);
        return {'closed': true};

      case HostMethods.terminalClear:
        terminals.clear(
          payload['terminalId'] as String,
          keep: (payload['keep'] as String?) ?? '',
        );
        return {'ok': true};

      case HostMethods.terminalList:
        return {
          'terminals': [
            for (final (info, output) in terminals.list())
              {...info.toJson(), 'output': output},
          ],
        };
    }
    throw ArgumentError.value(method, 'method', 'Not a terminal method');
  }
}
