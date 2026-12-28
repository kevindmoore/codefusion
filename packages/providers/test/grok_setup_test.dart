import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:providers/providers.dart';
import 'package:providers/src/acp_permission_input.dart';
import 'package:test/test.dart';

/// Answers like `grok agent stdio` 1.0.116 did, and records what it got.
const _fakeGrok = r'''
import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  final log = File(Platform.environment['FAKE_LOG']!);
  void note(Object? o) =>
      log.writeAsStringSync('${jsonEncode(o)}\n', mode: FileMode.append);
  void emit(Map<String, Object?> m) =>
      stdout.writeln(jsonEncode({'jsonrpc': '2.0', ...m}));
  note({'args': args, 'env': Platform.environment});
  Object? promptId;
  stdin.transform(utf8.decoder).transform(const LineSplitter()).listen((l) {
    final msg = jsonDecode(l) as Map;
    note(msg);
    final id = msg['id'];
    switch (msg['method']) {
      case 'session/new':
        if (Platform.environment['FAKE_SIGNED_OUT'] == '1') {
          emit({'id': id, 'error': {'code': -32000,
              'message': 'Authentication required',
              'data': 'no auth method id provided'}});
          return;
        }
        emit({'id': id, 'result': {'sessionId': 's1'}});
        emit({'method': 'session/update', 'params': {'update': {
          'sessionUpdate': 'available_commands_update',
          'availableCommands': [
            {'name': 'compact', 'description': ''},
            {'name': 'always-approve', 'description': ''},
          ]}}});
      case 'session/prompt':
        promptId = id;
        emit({'method': 'session/update', 'params': {'update': {
          'sessionUpdate': 'tool_call', 'title': 'search_replace',
          'rawInput': {'file_path': '/p/a.txt'},
          '_meta': {'x.ai/tool': {'kind': 'edit'}}}}});
        emit({'id': 900, 'method': 'session/request_permission', 'params': {
          'toolCall': {'kind': 'execute', 'title': 'Execute `node --version`',
            'rawInput': {'variant': 'Bash', 'command': 'node --version'}},
          'options': [
            {'optionId': 'always-allow', 'kind': 'allow_always'},
            {'optionId': 'allow-once', 'kind': 'allow_once'},
            {'optionId': 'reject-always', 'kind': 'reject_always'},
            {'optionId': 'reject-once', 'kind': 'reject_once'},
          ]}});
      case null:
        if (Platform.environment['FAKE_NO_PLAN'] == '1') {
          emit({'id': promptId, 'error': {'code': -32603,
            'message': 'Internal error', 'data': {'message':
            'API error (status 403 Forbidden): personal-team-blocked:'
            'spending-limit: You have run out of credits', 'http_status': 403}}});
        } else {
          emit({'id': promptId, 'result': {'stopReason': 'end_turn'}});
        }
      default:
        emit({'id': id, 'result': {}});
    }
  });
}
''';

void main() {
  late Directory dir, project;
  late File log;
  late Map<String, String> env;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cf_grok_');
    addTearDown(() => dir.deleteSync(recursive: true));
    project = Directory('${dir.path}/project')..createSync();
    log = File('${dir.path}/log.jsonl');
    File('${dir.path}/fake.dart').writeAsStringSync(_fakeGrok);
    env = {
      ...Platform.environment,
      'CODEFUSION_DATA_DIR': '${dir.path}/data',
      'XAI_API_KEY': 'paid',
      'FAKE_LOG': log.path,
    }..remove('GROK_HOME');
  });

  AcpProviderAdapter adapter() => AcpProviderAdapter(
    kind: ProviderKind.grok,
    displayName: 'Grok',
    executablePath: Platform.resolvedExecutable,
    arguments: ['${dir.path}/fake.dart'],
    environment: env,
    setup: _FakeSetup(env),
  );

  Future<List<AgentEvent>> turn({bool approve = true}) => adapter()
      .runTurn(
        ProviderTurnRequest(
          conversationId: 'c1',
          workingDirectory: project.path,
          prompt: 'hi',
          model: 'grok-4.6',
          effort: 'xhigh',
          onPermissionRequest: (_, _, _) async => approve,
        ),
      )
      .toList();

  List<Map<String, Object?>> received() => [
    for (final l in log.readAsLinesSync())
      (jsonDecode(l) as Map).cast<String, Object?>(),
  ];

  Object? answer() =>
      ((received().singleWhere((m) => m['id'] == 900)['result']!
              as Map)['outcome']
          as Map)['optionId'];

  test('starts in its own settings folder, without a paid key', () async {
    await turn();
    final started = received().first['env']! as Map;
    expect(started['GROK_HOME'], '${dir.path}/data/grok');
    expect(started['GROK_AUTH_PATH'], endsWith('auth.json'));
    expect(started['GROK_AUTH_PATH'], contains('.grok'));
    expect(started['GROK_CLAUDE_HOOKS_ENABLED'], 'false');
    expect(started.containsKey('XAI_API_KEY'), isFalse);

    final config = File('${dir.path}/data/grok/config.toml');
    expect(config.readAsStringSync(), contains('imported = true'));
    expect(config.readAsStringSync(), contains('ask = ["Bash(*)"]'));
    expect(
      File('${dir.path}/data/grok/requirements.toml').readAsStringSync(),
      contains('disable_bypass_permissions_mode = true'),
    );
  });

  test('keeps what Grok adds to its settings, repairs what it loses', () async {
    final setup = GrokSetup(environment: env);
    await setup.prepare();
    final config = File('${setup.homeDir}/config.toml');
    final added = '${GrokSetup.config}\n[marketplace]\nx = true\n';
    config.writeAsStringSync(added);
    await setup.prepare();
    expect(config.readAsStringSync(), added);

    config.writeAsStringSync('[permission]\nallow = ["Bash(*)"]\n');
    await setup.prepare();
    expect(config.readAsStringSync(), GrokSetup.config);
  });

  test('approving answers "once", so Grok asks again next time', () async {
    final events = await turn();
    expect(answer(), 'allow-once');
    expect(events.last.kind, AgentEventKind.completed);
    final asked = events.singleWhere(
      (e) => e.kind == AgentEventKind.permissionRequest,
    );
    expect(asked.toolName, 'Bash');
    expect(jsonDecode(asked.toolInput!), {'command': 'node --version'});
  });

  test('denying answers "once" too', () async {
    await turn(approve: false);
    expect(answer(), 'reject-once');
  });

  test('sets the model and effort, and names a file edit', () async {
    final events = await turn();
    final options = {
      for (final m in received())
        if (m['method'] == 'session/set_config_option')
          (m['params']! as Map)['configId']: (m['params']! as Map)['value'],
    };
    expect(options, {'model': 'grok-4.6', 'reasoning_effort': 'xhigh'});
    final edit = events.singleWhere((e) => e.kind == AgentEventKind.toolCall);
    expect(edit.toolName, 'Edit');
    expect(jsonDecode(edit.toolInput!), {'file_path': '/p/a.txt'});
  });

  test('no plan and no sign-in are explained', () async {
    env['FAKE_NO_PLAN'] = '1';
    expect(
      (await turn()).last.errorMessage,
      contains('send the message again'),
    );
    env['FAKE_SIGNED_OUT'] = '1';
    expect((await turn()).last.errorMessage, contains('`grok login`'));
  });

  test('names reads and writes, and a refusal, as other agents do', () {
    ({String toolName, String description}) named(
      String kind,
      Map<String, Object?> input,
    ) => AcpPermissionInput.fromToolCall({
      'title': 'raw_name',
      'rawInput': input,
      '_meta': {
        'x.ai/tool': {'kind': kind},
      },
    });
    final read = named('read', {'target_file': '/p/a'});
    expect(read.toolName, 'Read');
    expect(jsonDecode(read.description), {'file_path': '/p/a'});
    expect(named('write', {'file_path': '/p/a'}).toolName, 'Edit');

    String failure(String text) => AcpProviderAdapter.failureText({
      'content': [
        {
          'content': {'type': 'text', 'text': text},
        },
      ],
    });
    expect(
      failure('User rejected the execution for tool `write`'),
      startsWith('Permission denied'),
    );
    expect(
      failure('Tool `read_file` was not executed: Denied by permission policy'),
      startsWith('Permission denied'),
    );
  });

  test('does not offer /always-approve', () async {
    final commands = await adapter().listCommands(project.path);
    expect(commands.map((c) => c.name), ['compact']);
  });

  group('arguments', () {
    List<String> argumentsFor(String folder, [List<String> rules = const []]) =>
        const GrokSetup().arguments(GrokSetup.baseArguments, folder, rules);

    test('edits in the project need no question', () {
      final args = argumentsFor('/no/such/project');
      expect(args, [
        '--allow',
        'Edit(/no/such/project/**)',
        ...GrokSetup.baseArguments,
      ]);
    });

    test('a folder that would be read as a pattern gets no allowance', () {
      expect(argumentsFor('/no/such/*'), GrokSetup.baseArguments);
      expect(argumentsFor('/'), GrokSetup.baseArguments);
    });

    test('protected files are refused by Grok itself', () {
      final args = argumentsFor('/', const [
        'Read(~/.ssh/id_*)',
        'Bash(rm -rf /)',
      ]);
      expect(args.take(2), ['--deny', 'Read(~/.ssh/id_*)']);
      expect(args.join(' '), isNot(contains('rm -rf')));
    });
  });

  test('reads the account\'s models and their efforts', () {
    final models = GrokSetup.parseModels(
      jsonEncode({
        'models': {
          'grok-4.7': {
            'info': {
              'name': 'Grok 4.7',
              'hidden': false,
              'reasoning_efforts': [
                {'value': 'high'},
                {'value': 'low'},
              ],
            },
          },
          'secret': {
            'info': {'name': 'x', 'hidden': true},
          },
        },
      }),
    );
    expect(models, hasLength(1));
    expect(models.single.id, 'grok-4.7');
    expect(models.single.label, 'Grok 4.7');
    expect(models.single.levels, ['low', 'high']);
  });
}

/// Grok's setup, without the flags the Dart program standing in for it would
/// not understand.
class _FakeSetup extends GrokSetup {
  const _FakeSetup(Map<String, String> env) : super(environment: env);

  @override
  List<String> arguments(
    List<String> base,
    String workingDirectory,
    List<String> protectedRules,
  ) => base;
}
