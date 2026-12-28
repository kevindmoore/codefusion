import 'dart:convert';
import 'dart:io';

import 'package:core/io.dart';
import 'package:providers/src/acp_agent_setup.dart';

/// Runs Grok (`grok agent stdio`) so that every command it wants to run is
/// put to CodeFusion.
///
/// Left alone, Grok loads the `allow` rules in `~/.claude/settings.json` and
/// runs whatever they cover without asking. Its switch for that is a setting
/// in its own `config.toml`, so CodeFusion starts it with a settings folder
/// of its own ([homeDir]) and only borrows the user's sign-in. The user's
/// `~/.grok` is never written.
class GrokSetup extends AcpAgentSetup {
  const GrokSetup({this.environment});

  /// Replaces the Host's environment (tests).
  final Map<String, String>? environment;

  static const executable = 'grok';

  /// `--no-leader`: a shared Grok process would keep its own permissions.
  static const baseArguments = ['agent', '--no-leader', 'stdio'];

  /// `imported` makes Grok skip Claude's `allow` rules and still keep its
  /// `deny` and `ask` ones. The `ask` rule sends CodeFusion every command,
  /// also those Grok would run unasked or a project's own rules allow.
  static const config = '''
[cli]
auto_update = false

[claude_compat]
imported = true

[permission]
ask = ["Bash(*)"]
''';

  /// Turns off Grok's own `/always-approve`: CodeFusion's danger mode is the
  /// only way to skip questions.
  static const requirements = '''
[ui]
disable_bypass_permissions_mode = true
''';

  PlatformEnv get _platform => PlatformEnv(environment: environment);

  /// Grok's settings, sessions and caches for CodeFusion's turns.
  String get homeDir => _platform.paths.join(_platform.dataDir, 'grok');

  /// Where `grok login` saves the user's sign-in.
  String get authPath {
    final env = _platform.env;
    final named = env['GROK_AUTH_PATH'];
    if (named != null && named.isNotEmpty) return named;
    final home = env['GROK_HOME'];
    return home != null && home.isNotEmpty
        ? _platform.paths.join(home, 'auth.json')
        : _platform.inHome(['.grok', 'auth.json']);
  }

  @override
  String get effortConfigId => 'reasoning_effort';

  @override
  Set<String> get hiddenCommands => const {'always-approve'};

  @override
  List<String> arguments(
    List<String> base,
    String workingDirectory,
    List<String> protectedRules,
  ) => [
    // Like Claude Code's `acceptEdits`: edits inside the project run without
    // a question. Grok's own `acceptEdits` mode needs its background service.
    for (final folder in _folders(workingDirectory)) ...[
      '--allow',
      'Edit($folder/**)',
    ],
    // Grok reads files without asking, so CodeFusion can't refuse these
    // itself. Protected commands need no rule: every command is asked.
    for (final rule in protectedRules)
      if (rule.startsWith('Read(') || rule.startsWith('Edit(')) ...[
        '--deny',
        rule,
      ],
    ...base,
  ];

  /// [directory] as given and with links resolved. A path holding a pattern
  /// character can't be written as a rule, so its edits are asked instead.
  static Set<String> _folders(String directory) {
    final paths = {directory};
    try {
      paths.add(Directory(directory).resolveSymbolicLinksSync());
    } on FileSystemException {
      // Not there: starting the agent reports it.
    }
    return {
      for (final p in paths)
        if (!RegExp(r'[*?\[\]{}()]').hasMatch(p))
          p.replaceAll(r'\', '/').replaceFirst(RegExp(r'/+$'), ''),
    }..remove('');
  }

  @override
  Future<Map<String, String>> prepare() async {
    await Directory(homeDir).create(recursive: true);
    await _ensure('config.toml', config);
    await _ensure('requirements.toml', requirements);
    return {
      'GROK_HOME': homeDir,
      'GROK_AUTH_PATH': authPath,
      'GROK_DISABLE_AUTOUPDATER': '1',
      // CodeFusion sends its own context; the user's Claude and Cursor
      // hooks, servers and instructions are not meant for Grok.
      for (final app in const ['CLAUDE', 'CURSOR'])
        for (final part in const ['HOOKS', 'MCPS', 'RULES', 'AGENTS', 'SKILLS'])
          'GROK_${app}_${part}_ENABLED': 'false',
    };
  }

  /// Writes [name] unless it already starts with [content] (Grok adds its
  /// own sections below). Renamed into place, so an agent starting at the
  /// same moment never reads half a file.
  Future<void> _ensure(String name, String content) async {
    final file = File(_platform.paths.join(homeDir, name));
    if (await file.exists() &&
        (await file.readAsString()).startsWith(content)) {
      return;
    }
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final draft = File('${file.path}.$pid.$stamp');
    await draft.writeAsString(content, flush: true);
    await draft.rename(file.path);
  }

  @override
  String? explain(String error) {
    if (error.contains('spending-limit') || error.contains('out of credits')) {
      // Seen on about half the requests of an account with 1% of its weekly
      // limit used, so this can't say the plan is missing.
      return 'xAI refused the turn, saying the account is out of credits or '
          'has no subscription. If https://grok.com/?_s=usage shows usage '
          'left, this is a fault at xAI: send the message again. Otherwise '
          'run `grok login` with the account that has the plan.';
    }
    if (error.contains('Authentication required') ||
        error.contains('no auth method id')) {
      return 'Grok is not signed in. Run `grok login`.';
    }
    return null;
  }

  /// The models in Grok's `models_cache.json`, which `grok models` refreshes
  /// for the signed-in account.
  static List<({String id, String label, List<String> levels})> parseModels(
    String json,
  ) {
    final decoded = jsonDecode(json);
    final models = decoded is Map ? decoded['models'] : null;
    if (models is! Map) return const [];
    return [
      for (final MapEntry(:key, :value) in models.entries)
        if (value case {'info': final Map<dynamic, dynamic> info}
            when info['hidden'] != true)
          (
            id: '$key',
            label: info['name'] is String ? info['name'] as String : '$key',
            // Grok lists the strongest first; the picker starts at the lowest.
            levels: [
              if (info['reasoning_efforts'] case final List<dynamic> efforts)
                for (final e in efforts.reversed)
                  if (e case {'value': final String level}) level,
            ],
          ),
    ];
  }

  /// Reads [parseModels] from [homeDir]; empty when there is no cache.
  Future<List<({String id, String label, List<String> levels})>>
  cachedModels() async {
    final file = File(_platform.paths.join(homeDir, 'models_cache.json'));
    if (!await file.exists()) return const [];
    return parseModels(await file.readAsString());
  }
}
