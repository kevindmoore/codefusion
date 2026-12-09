import 'dart:io';

import 'package:codefusion_host/src/routing/claude_cli_classifier.dart';
import 'package:codefusion_host/src/routing/router_classifier.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:codefusion_host/src/routing/router_prompt.dart';
import 'package:codefusion_host/src/routing/router_unavailable.dart';
import 'package:codefusion_host/src/routing/turn_router.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

import 'fake_router_starter.dart';

const _claude = RouterEndpointConfig();

const _answer = {
  'kind': 'build',
  'tier': 3,
  'confidence': 0.8,
  'reason': 'several layers',
};

ClaudeCliClassifier _classifier(
  FakeRouterStarter starter, {
  Duration timeout = ClaudeCliClassifier.defaultTimeout,
  Map<String, String> env = const {'HOME': '/Users/me', 'PATH': '/usr/bin'},
}) => ClaudeCliClassifier(
  executablePath: '/opt/claude',
  startProcess: starter.call,
  environment: env,
  timeout: timeout,
);

Matcher _unavailable(String text) => isA<RouterUnavailable>().having(
  (e) => e.message,
  'message',
  contains(text),
);

void main() {
  group('ClaudeCliClassifier', () {
    test(
      'spawns claude -p like the spike and reads structured_output',
      () async {
        final starter = FakeRouterStarter(
          () => FakeRouterProcess(stdout: cliResult(_answer)),
        );
        final c = await _classifier(starter).classify(
          _claude,
          prompt: 'add offline support',
          trackedFiles: 120,
          earlierRequest: 'make a sync engine',
        );
        expect((c.kind, c.tier, c.reason), ('build', 3, 'several layers'));
        expect(c.confidence, 0.8);

        final spawn = starter.spawns.single;
        expect(spawn.executable, '/opt/claude');
        expect(spawn.runInShell, isFalse);
        expect(spawn.includeParentEnvironment, isFalse);
        expect(spawn.workingDirectory, Directory.systemTemp.path);
        expect(spawn.args, [
          '-p',
          '--model', 'haiku', //
          '--tools', '',
          '--setting-sources', '',
          '--strict-mcp-config',
          '--disable-slash-commands',
          '--no-session-persistence',
          '--effort', 'low',
          '--system-prompt', RouterPrompt.systemPrompt,
          '--output-format', 'json',
          '--json-schema', isA<String>(),
          'Project: 120 tracked files.\n'
              'Earlier request: make a sync engine\n'
              'Request: add offline support',
        ]);
        expect(spawn.args, isNot(contains('--bare')));
        expect(
          spawn.args[spawn.args.indexOf('--json-schema') + 1],
          contains('"tier"'),
        );
      },
    );

    test('the child environment has no API keys', () async {
      final starter = FakeRouterStarter(
        () => FakeRouterProcess(stdout: cliResult(_answer)),
      );
      await _classifier(
        starter,
        env: {
          'HOME': '/Users/me',
          'ANTHROPIC_API_KEY': 'sk-ant-secret',
          'ANTHROPIC_AUTH_TOKEN': 'tok',
          'ANTHROPIC_BASE_URL': 'https://proxy',
          'OPENAI_API_KEY': 'sk-openai',
          'CLAUDE_CODE_USE_BEDROCK': '1',
        },
      ).classify(_claude, prompt: 'p');
      final env = starter.spawns.single.environment!;
      expect(env['HOME'], '/Users/me');
      for (final key in [
        'ANTHROPIC_API_KEY',
        'ANTHROPIC_AUTH_TOKEN',
        'ANTHROPIC_BASE_URL',
        'OPENAI_API_KEY',
        'CLAUDE_CODE_USE_BEDROCK',
      ]) {
        expect(env, isNot(contains(key)));
      }
    });

    test('uses the configured Claude model', () async {
      final starter = FakeRouterStarter(
        () => FakeRouterProcess(stdout: cliResult(_answer)),
      );
      await _classifier(starter)
          .classify(_claude.copyWith(claudeModel: 'sonnet'), prompt: 'p');
      final args = starter.spawns.single.args;
      expect(args[args.indexOf('--model') + 1], 'sonnet');
    });

    test('a slow CLI is killed and the turn falls back', () async {
      final process = FakeRouterProcess(hang: true);
      final starter = FakeRouterStarter(() => process);
      await expectLater(
        _classifier(
          starter,
          timeout: const Duration(milliseconds: 50),
        ).classify(_claude, prompt: 'p'),
        throwsA(_unavailable('timed out')),
      );
      expect(process.killed, isNotEmpty);
    });

    test('output that is not JSON is unavailable', () async {
      final starter = FakeRouterStarter(
        () => FakeRouterProcess(stdout: 'Hello, I am Claude'),
      );
      await expectLater(
        _classifier(starter).classify(_claude, prompt: 'p'),
        throwsA(_unavailable('invalid JSON')),
      );
    });

    test('an answer outside the schema is unavailable', () async {
      final starter = FakeRouterStarter(
        () => FakeRouterProcess(
          stdout: cliResult({..._answer, 'kind': 'poetry'}),
        ),
      );
      await expectLater(
        _classifier(starter).classify(_claude, prompt: 'p'),
        throwsA(_unavailable('unknown kind')),
      );
    });

    test('a non-zero exit is unavailable; signed out says so', () async {
      var starter = FakeRouterStarter(
        () => FakeRouterProcess(stderr: 'boom', exitCode: 1),
      );
      await expectLater(
        _classifier(starter).classify(_claude, prompt: 'p'),
        throwsA(_unavailable('failed (exit 1)')),
      );
      starter = FakeRouterStarter(
        () => FakeRouterProcess(
          stdout:
              '{"type":"result","is_error":true,'
              '"result":"Invalid API key · Please run /login"}',
          exitCode: 1,
        ),
      );
      await expectLater(
        _classifier(starter).classify(_claude, prompt: 'p'),
        throwsA(_unavailable('not signed in')),
      );
    });

    test('a missing CLI is unavailable', () async {
      final c = ClaudeCliClassifier(
        executablePath: 'claude',
        startProcess: (
          exe,
          args, {
          workingDirectory,
          environment,
          includeParentEnvironment = true,
          runInShell = false,
        }) => throw const ProcessException('claude', [], 'not found'),
      );
      await expectLater(
        c.classify(_claude, prompt: 'p'),
        throwsA(_unavailable('Claude CLI not found')),
      );
    });
  });

  group('Auto with the Claude router', () {
    Future<TurnRouter> router(
      RouterEndpointConfig config,
      FakeRouterStarter starter,
    ) async {
      final store = RouterConfigStore(null);
      await store.save(config);
      return TurnRouter(
        configStore: store,
        countTrackedFiles: (_) async => 40,
        classify: RouterClassifier(claude: _classifier(starter)).classify,
      );
    }

    test('routes through the CLI and names its model', () async {
      final starter = FakeRouterStarter(
        () => FakeRouterProcess(stdout: cliResult(_answer)),
      );
      final d = await (await router(_claude, starter)).decide(
        conversationId: 'c',
        prompt: 'p',
        workingDirectory: '/tmp',
        providerAvailable: (_) => true,
      );
      expect(d.fallback, isFalse);
      expect((d.model, d.effort), ('opus', 'high'));
      expect(d.routerModel, 'haiku');
      expect(starter.spawns, hasLength(1));
    });

    test('a CLI failure takes the usual fallback path', () async {
      final starter = FakeRouterStarter(
        () => FakeRouterProcess(stdout: 'nope', exitCode: 2),
      );
      final d = await (await router(
        _claude,
        starter,
      )).decide(conversationId: 'c', prompt: 'p', workingDirectory: '/tmp');
      expect(d.fallback, isTrue);
      expect((d.kind, d.tier, d.model), ('build', 2, 'sonnet'));
      expect(d.note, contains('Claude router failed'));
    });

    test('without Claude installed it falls back without spawning', () async {
      final starter = FakeRouterStarter(
        () => FakeRouterProcess(stdout: cliResult(_answer)),
      );
      final d = await (await router(_claude, starter)).decide(
        conversationId: 'c',
        prompt: 'p',
        workingDirectory: '/tmp',
        providerAvailable: (p) => p != ProviderKind.claudeCode,
      );
      expect(d.fallback, isTrue);
      expect(d.note, contains('Claude CLI'));
      expect(starter.spawns, isEmpty);
    });

    test('the local backend never starts the CLI', () async {
      final starter = FakeRouterStarter(
        () => FakeRouterProcess(stdout: cliResult(_answer)),
      );
      final d = await (await router(
        const RouterEndpointConfig(
          backend: RouterBackend.local,
          baseUrl: 'http://127.0.0.1:9/v1',
          model: 'm',
          timeoutMs: 300,
        ),
        starter,
      )).decide(conversationId: 'c', prompt: 'p', workingDirectory: '/tmp');
      expect(d.fallback, isTrue);
      expect(starter.spawns, isEmpty);
    });
  });
}
