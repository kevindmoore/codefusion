import 'package:core/core.dart';
import 'package:host_client/host_client.dart';

/// Shells the Host runs for the app's terminal panel.
extension HostClientTerminalActions on HostClient {
  /// Starts a shell in the project's root folder.
  Future<TerminalInfo> openTerminal(
    String projectId, {
    int cols = 80,
    int rows = 24,
  }) async {
    final res = await request(HostMethods.terminalOpen, {
      'projectId': projectId,
      'cols': cols,
      'rows': rows,
    });
    return TerminalInfo.fromJson(
      (res['terminal'] as Map).cast<String, Object?>(),
    );
  }

  Future<void> terminalInput(String terminalId, String data) => request(
    HostMethods.terminalInput,
    {'terminalId': terminalId, 'data': data},
  );

  Future<void> resizeTerminal(String terminalId, int cols, int rows) => request(
    HostMethods.terminalResize,
    {'terminalId': terminalId, 'cols': cols, 'rows': rows},
  );

  /// Drops the output the Host has kept for the shell, except [keep].
  Future<void> clearTerminal(String terminalId, {String keep = ''}) => request(
    HostMethods.terminalClear,
    {'terminalId': terminalId, 'keep': keep},
  );

  Future<void> closeTerminal(String terminalId) =>
      request(HostMethods.terminalClose, {'terminalId': terminalId});

  /// The Host's shells, each with the output it has kept for redrawing.
  Future<List<(TerminalInfo, String)>> listTerminals() async {
    final res = await request(HostMethods.terminalList);
    return [
      for (final raw in (res['terminals'] as List? ?? const []))
        if (raw is Map)
          (
            TerminalInfo.fromJson(raw.cast<String, Object?>()),
            (raw['output'] as String?) ?? '',
          ),
    ];
  }
}
