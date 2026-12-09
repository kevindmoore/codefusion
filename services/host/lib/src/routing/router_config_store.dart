import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';

/// Persists the user's [RouterEndpointConfig] as human-editable JSON next to the Host
/// token (`~/.codefusion/router.json`). The file can hold an API key, so it is
/// owner-only on POSIX systems.
///
/// No file means the defaults: the Claude router on Haiku. A file from
/// before the `backend` field keeps its local server (see
/// [RouterEndpointConfig.fromJson]).
class RouterConfigStore {
  RouterConfigStore(this.file);

  final File? file;
  RouterEndpointConfig? _cached;

  Future<RouterEndpointConfig> load() async {
    if (_cached != null) return _cached!;
    final f = file;
    if (f == null || !await f.exists()) {
      return _cached = const RouterEndpointConfig();
    }
    RouterEndpointConfig? parsed;
    try {
      final json = jsonDecode(await f.readAsString());
      parsed = RouterEndpointConfig.fromJson(
        (json as Map).cast<String, Object?>(),
      );
      // A hand-edited file gets the same checks as a save: no cleartext
      // router off this machine, no timeout that fails every turn.
      validate(parsed);
      return _cached = parsed;
    } catch (e) {
      stderr.writeln('CodeFusion: ignoring unreadable ${f.path}: $e');
      // A rejected local router stays local but unset (Auto falls back and
      // says so) rather than quietly switching to Claude.
      return _cached = RouterEndpointConfig(
        backend: parsed?.backend ?? RouterBackend.claude,
      );
    }
  }

  Future<RouterEndpointConfig> save(RouterEndpointConfig input) async {
    validate(input);
    // Store only the cells that differ from the defaults, so future default
    // changes still reach rows the user never edited.
    final config = input.copyWith(
      routingTable: RoutingCells.diff(input.routingTable),
    );
    final f = file;
    if (f != null) {
      await f.parent.create(recursive: true);
      if (!await f.exists()) await f.create();
      if (!Platform.isWindows) {
        await Process.run('chmod', ['600', f.path], runInShell: false);
      }
      await f.writeAsString(
        const JsonEncoder.withIndent('  ').convert(config.toJson()),
      );
    }
    return _cached = config;
  }

  static final _claudeModel = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._\[\]-]{0,63}$');

  /// Prompts contain code, so a router off this machine must use https.
  static void validate(RouterEndpointConfig config) {
    if (config.fableDailyCap < 0 || config.fableDailyCap > 1000) {
      throw ArgumentError('Fable daily cap must be 0–1000 (0 = no cap)');
    }
    for (final MapEntry(key: kind, value: row) in config.routingTable.entries) {
      if (!RoutingCells.kinds.contains(kind)) {
        throw ArgumentError('Unknown routing kind: $kind');
      }
      if (row.length != 4 || !row.every(RoutingCells.isValidCell)) {
        throw ArgumentError(
          'Routing row "$kind" needs four model:effort cells',
        );
      }
    }
    // Passed to the CLI as `--model`; an alias such as `haiku` or a full id.
    if (!_claudeModel.hasMatch(config.claudeModel.trim())) {
      throw ArgumentError(
        'Claude router model must be an alias such as haiku, '
        'not "${config.claudeModel}"',
      );
    }
    final local = config.localModel.trim();
    if (local.isNotEmpty && !local.contains('/')) {
      throw ArgumentError(
        'Local model must be an OpenCode id such as lmstudio/<model>',
      );
    }
    for (final cell in config.localCells) {
      final parts = cell.split(':');
      if (parts.length != 2 ||
          !RoutingCells.kinds.contains(parts[0]) ||
          !const ['1', '2', '3', '4'].contains(parts[1])) {
        throw ArgumentError('Local cell must be kind:tier, not "$cell"');
      }
    }
    if (config.baseUrl.trim().isEmpty) return;
    final uri = Uri.tryParse(config.baseUrl.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw ArgumentError('Router URL is not valid: ${config.baseUrl}');
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw ArgumentError('Router URL must be http or https');
    }
    const loopback = {'127.0.0.1', 'localhost', '::1', '[::1]'};
    if (uri.scheme == 'http' && !loopback.contains(uri.host)) {
      throw ArgumentError(
        'A router on another machine must use https:// (prompts contain code)',
      );
    }
    if (config.timeoutMs < 200 || config.timeoutMs > 60000) {
      throw ArgumentError('Router timeout must be 200–60000 ms');
    }
  }
}
