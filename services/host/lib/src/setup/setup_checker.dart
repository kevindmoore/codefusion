import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/setup/tool_locator.dart';
import 'package:core/core.dart';
import 'package:providers/providers.dart';

/// Runs a found tool and returns its exit code and output.
typedef SetupRun =
    Future<({int exitCode, String stdout, String stderr})> Function(
      String executable,
      List<String> args,
      Duration timeout,
    );

/// Lists the model ids a server at an OpenAI-compatible base URL serves, or
/// returns `null` if nothing answers there.
typedef SetupFetchModels = Future<List<String>?> Function(String baseUrl);

/// A tool the setup screen looks for.
typedef SetupToolSpec = ({
  String id,
  String name,
  SetupItemKind kind,
  String executable,
  String docsUrl,
  ProviderKind? provider,
});

/// Checks which coding tools and local model servers this Mac has, for the
/// first-run setup screen. It only looks; it never installs anything.
class SetupChecker {
  SetupChecker({
    ToolLocator? locator,
    SetupRun? run,
    SetupFetchModels? fetchModels,
    this.routerBaseUrl,
  }) : locator = locator ?? ToolLocator(),
       _run = run ?? _defaultRun,
       _fetchModels = fetchModels ?? _defaultFetchModels;

  final ToolLocator locator;
  final SetupRun _run;
  final SetupFetchModels _fetchModels;

  /// The router's configured server, checked before the usual local ports.
  final Future<String?> Function()? routerBaseUrl;

  static const tools = <SetupToolSpec>[
    (
      id: 'claude',
      name: 'Claude Code',
      kind: SetupItemKind.provider,
      executable: 'claude',
      docsUrl: 'https://docs.claude.com/en/docs/claude-code/setup',
      provider: ProviderKind.claudeCode,
    ),
    (
      id: 'codex',
      name: 'Codex',
      kind: SetupItemKind.provider,
      executable: 'codex',
      docsUrl: 'https://github.com/openai/codex',
      provider: ProviderKind.codex,
    ),
    (
      id: 'antigravity',
      name: 'Antigravity',
      kind: SetupItemKind.provider,
      executable: 'agy',
      docsUrl: 'https://antigravity.google',
      provider: ProviderKind.antigravity,
    ),
    (
      id: 'grok',
      name: 'Grok',
      kind: SetupItemKind.provider,
      executable: GrokSetup.executable,
      docsUrl: 'https://docs.x.ai',
      provider: ProviderKind.grok,
    ),
    (
      id: 'opencode',
      name: 'OpenCode',
      kind: SetupItemKind.provider,
      executable: 'opencode',
      docsUrl: 'https://opencode.ai',
      provider: ProviderKind.openCode,
    ),
    (
      id: 'git',
      name: 'Git',
      kind: SetupItemKind.tool,
      executable: 'git',
      docsUrl: 'https://git-scm.com/downloads',
      provider: null,
    ),
    (
      id: 'flutter',
      name: 'Flutter SDK',
      kind: SetupItemKind.tool,
      executable: 'flutter',
      docsUrl: 'https://docs.flutter.dev/get-started/install',
      provider: null,
    ),
    (
      // Optional: lets a phone reach this Mac away from home.
      id: 'cloudflared',
      name: 'Cloudflare tunnel (phone access away from home)',
      kind: SetupItemKind.tool,
      executable: 'cloudflared',
      docsUrl:
          'https://developers.cloudflare.com/cloudflare-one/connections/'
          'connect-networks/downloads/',
      provider: null,
    ),
  ];

  /// Well-known local servers, tried when the router names none that answers.
  /// Suggestions only: whatever answers is reported, nothing is saved.
  static const localServers = <({String name, String baseUrl})>[
    (name: 'LM Studio', baseUrl: 'http://127.0.0.1:1234/v1'),
    (name: 'Ollama', baseUrl: 'http://127.0.0.1:11434/v1'),
  ];

  /// Checks everything at once; each check has its own time limit.
  Future<List<SetupItem>> checkAll() async {
    locator.reset();
    return Future.wait([
      for (final t in tools) checkTool(t),
      checkModelServer(),
    ]);
  }

  Future<SetupItem> checkTool(SetupToolSpec spec) async {
    SetupItem item(
      SetupItemState state, {
      String? at,
      String? v,
      String? why,
    }) => SetupItem(
      id: spec.id,
      name: spec.name,
      kind: spec.kind,
      state: state,
      location: at,
      version: v,
      detail: why,
      docsUrl: spec.docsUrl,
      provider: spec.provider?.name,
    );

    final path = await locator.find(spec.executable);
    if (path == null) {
      return item(
        SetupItemState.missing,
        why:
            '`${spec.executable}` was not found on PATH or in the usual '
            'install folders.',
      );
    }
    // Flutter can take a while the first time it runs.
    final limit = Duration(seconds: spec.id == 'flutter' ? 30 : 10);
    try {
      final res = await _run(path, const ['--version'], limit);
      final out = _firstLine(res.stdout) ?? _firstLine(res.stderr);
      if (res.exitCode != 0) {
        return item(
          SetupItemState.broken,
          at: path,
          why:
              '`${spec.executable} --version` failed (exit ${res.exitCode})'
              '${out == null ? '' : ': $out'}',
        );
      }
      return item(SetupItemState.ready, at: path, v: out);
    } on TimeoutException {
      return item(
        SetupItemState.broken,
        at: path,
        why:
            '`${spec.executable} --version` did not answer in '
            '${limit.inSeconds} s.',
      );
    } on ProcessException catch (e) {
      return item(SetupItemState.broken, at: path, why: e.message);
    }
  }

  Future<SetupItem> checkModelServer() async {
    final configured = (await routerBaseUrl?.call())?.trim();
    final candidates = [
      if (configured != null && configured.isNotEmpty)
        (name: 'Router server', baseUrl: configured),
      ...localServers,
    ];
    for (final c in candidates) {
      final models = await _fetchModels(c.baseUrl);
      if (models == null) continue;
      final shown = models.take(3).join(', ');
      final more = models.length > 3 ? ' and ${models.length - 3} more' : '';
      return SetupItem(
        id: 'modelServer',
        name: 'Local model server',
        kind: SetupItemKind.modelServer,
        state: SetupItemState.ready,
        location: c.baseUrl,
        version: c.name,
        detail: models.isEmpty
            ? 'Answering, but no models are available.'
            : '${models.length} model${models.length == 1 ? '' : 's'}: '
                  '$shown$more',
        docsUrl: 'https://lmstudio.ai',
      );
    }
    return SetupItem(
      id: 'modelServer',
      name: 'Local model server',
      kind: SetupItemKind.modelServer,
      state: SetupItemState.missing,
      detail:
          'No OpenAI-compatible server answered at '
          '${candidates.map((c) => c.baseUrl).join(', ')}. Optional: '
          'needed for Auto routing and local models.',
      docsUrl: 'https://lmstudio.ai',
    );
  }

  static String? _firstLine(String text) {
    for (final line in const LineSplitter().convert(text)) {
      final t = line.trim();
      if (t.isNotEmpty) return t.length > 120 ? '${t.substring(0, 120)}…' : t;
    }
    return null;
  }

  static Future<({int exitCode, String stdout, String stderr})> _defaultRun(
    String executable,
    List<String> args,
    Duration timeout,
  ) async {
    final process = await Process.start(executable, args, runInShell: false);
    final out = process.stdout.transform(utf8.decoder).join();
    final err = process.stderr.transform(utf8.decoder).join();
    try {
      final code = await process.exitCode.timeout(timeout);
      return (exitCode: code, stdout: await out, stderr: await err);
    } on TimeoutException {
      process.kill();
      rethrow;
    }
  }

  static Future<List<String>?> _defaultFetchModels(String baseUrl) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      final base = baseUrl.endsWith('/')
          ? baseUrl.substring(0, baseUrl.length - 1)
          : baseUrl;
      final req = await client.getUrl(Uri.parse('$base/models'));
      final res = await req.close().timeout(const Duration(seconds: 3));
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      final data = (jsonDecode(body) as Map)['data'];
      return [
        if (data is List)
          for (final m in data)
            if (m is Map && m['id'] is String) m['id'] as String,
      ];
    } on Object {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
