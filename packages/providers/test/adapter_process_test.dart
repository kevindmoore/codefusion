@TestOn('mac-os || linux')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

/// Real child processes (small shell scripts standing in for the CLIs), to
/// check what every adapter passes to and gets from its process.
void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('cf-adapter-'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<String> script(String name, String body) async {
    final f = File('${dir.path}/$name')..writeAsStringSync('#!/bin/sh\n$body');
    await Process.run('chmod', ['+x', f.path], runInShell: false);
    return f.path;
  }

  Map<String, String> baseEnv() => {
    'PATH': '/usr/bin:/bin',
    'OPENAI_API_KEY': 'sk-openai',
    'ANTHROPIC_API_KEY': 'sk-ant',
    'GEMINI_API_KEY': 'gem',
    'GOOGLE_API_KEY': 'goog',
    'ANTHROPIC_AUTH_TOKEN': 'tok',
    'ANTHROPIC_BASE_URL': 'https://proxy.example',
    'OPENROUTER_API_KEY': 'or',
    'CLAUDE_CODE_USE_BEDROCK': '1',
    'CLAUDE_CODE_USE_VERTEX': '1',
    'KEEP_ME': 'yes',
    'CF_ENV_OUT': '${dir.path}/env.txt',
  };

  ProviderTurnRequest request() => ProviderTurnRequest(
    conversationId: 'c1',
    workingDirectory: dir.path,
    prompt: 'hi',
  );

  Map<String, AiProviderAdapter Function(String exe)> adapters() => {
    'claude': (exe) =>
        ClaudeCodeAdapter(executablePath: exe, environment: baseEnv()),
    'codex': (exe) => CodexAdapter(executablePath: exe, environment: baseEnv()),
    'acp': (exe) => AcpProviderAdapter(
      kind: ProviderKind.antigravity,
      displayName: 'Antigravity',
      executablePath: exe,
      environment: baseEnv(),
    ),
  };

  // A write to an agent that stopped reading used to surface as an
  // uncaught "Broken pipe" (it failed CI on Linux, and would crash the
  // Host). This agent closes its input, then answers `initialize`, so the
  // adapter's next request always hits a closed pipe.
  test(
    'acp: an agent that stops reading ends the turn with an error',
    () async {
      final exe = await script(
        'deaf.sh',
        'exec 0<&-\n'
            r"""echo '{"jsonrpc":"2.0","id":1,"result":{}}'"""
            '\nsleep 0.5\nexit 3',
      );
      final events = await adapters()['acp']!(exe).runTurn(request()).toList();
      expect(events.last.kind, AgentEventKind.failed);
      expect(events.last.errorMessage, contains('exited with code 3'));
    },
  );

  for (final MapEntry(key: name, value: make) in adapters().entries) {
    test('$name never passes paid API keys to its process', () async {
      final exe = await script('env.sh', r'/usr/bin/env > "$CF_ENV_OUT"');
      await make(exe).runTurn(request()).toList();
      final env = File('${dir.path}/env.txt').readAsStringSync();
      expect(env, contains('KEEP_ME=yes'));
      // Every key in baseEnv but PATH, KEEP_ME and CF_ENV_OUT bills the user.
      final paid = baseEnv().keys.where(
        (k) => !{'PATH', 'KEEP_ME', 'CF_ENV_OUT'}.contains(k),
      );
      for (final key in {...paid, ...ProviderEnvironment.paidApiKeys}) {
        expect(env, isNot(contains('$key=')), reason: key);
      }
    });

    test('$name reports Stop as cancelled, not failed', () async {
      final exe = await script('sleep.sh', 'exec sleep 30');
      for (final delay in [Duration.zero, const Duration(milliseconds: 300)]) {
        final adapter = make(exe);
        final events = adapter.runTurn(request()).toList();
        await Future<void>.delayed(delay);
        await adapter.cancel('c1');
        final kinds = (await events.timeout(const Duration(seconds: 10)))
            .map((e) => e.kind)
            .toList();
        expect(kinds, contains(AgentEventKind.cancelled), reason: '$delay');
        expect(kinds, isNot(contains(AgentEventKind.failed)), reason: '$delay');
      }
    });
  }

  test(
    'claude Stop during an unanswered permission prompt ends the turn',
    () async {
      final ask = jsonEncode({
        'type': 'control_request',
        'request_id': 'r1',
        'request': {
          'subtype': 'can_use_tool',
          'tool_name': 'Bash',
          'input': {'command': 'ls'},
        },
      });
      File('${dir.path}/ask.json').writeAsStringSync('$ask\n');
      final exe = await script(
        'ask.sh',
        'cat "${dir.path}/ask.json"\nexec sleep 30',
      );
      final asked = Completer<void>();
      final adapter = ClaudeCodeAdapter(
        executablePath: exe,
        environment: baseEnv(),
      );
      final events = adapter
          .runTurn(
            ProviderTurnRequest(
              conversationId: 'c1',
              workingDirectory: dir.path,
              prompt: 'hi',
              // The user never answers.
              onPermissionRequest: (_, _, _) {
                asked.complete();
                return Completer<bool>().future;
              },
            ),
          )
          .toList();
      await asked.future.timeout(const Duration(seconds: 10));
      await adapter.cancel('c1');
      final kinds = (await events.timeout(const Duration(seconds: 10)))
          .map((e) => e.kind)
          .toList();
      expect(kinds.last, AgentEventKind.cancelled);
    },
  );

  // What Claude 2.1 really sends when it backgrounds a command: a `result`,
  // then (once the command ends) it resumes and asks for permission.
  String claudeJson(Map<String, Object?> m) => jsonEncode(m);
  final bgStarted = claudeJson({
    'type': 'system',
    'subtype': 'background_tasks_changed',
    'tasks': [
      {'task_id': 'b1', 'task_type': 'local_bash'},
    ],
  });
  final result = claudeJson({'type': 'result', 'subtype': 'success'});
  final bgDone = claudeJson({
    'type': 'system',
    'subtype': 'background_tasks_changed',
    'tasks': <Object>[],
  });
  final askTouch = claudeJson({
    'type': 'control_request',
    'request_id': 'r9',
    'request': {
      'subtype': 'can_use_tool',
      'tool_name': 'Bash',
      'input': {'command': 'touch marker.txt'},
    },
  });

  test('claude permission prompts still work after a result, while background '
      'work is running', () async {
    File('${dir.path}/a.json').writeAsStringSync('$bgStarted\n$result\n');
    File('${dir.path}/b.json').writeAsStringSync('$bgDone\n$askTouch\n');
    File('${dir.path}/c.json').writeAsStringSync('$result\n');
    final exe = await script('bg.sh', '''
read -r prompt
cat "${dir.path}/a.json"
sleep 0.3
cat "${dir.path}/b.json"
if read -r answer; then echo "\$answer" > "${dir.path}/answer.txt"; fi
cat "${dir.path}/c.json"
cat > /dev/null
''');
    final events =
        await ClaudeCodeAdapter(executablePath: exe, environment: baseEnv())
            .runTurn(
              ProviderTurnRequest(
                conversationId: 'c1',
                workingDirectory: dir.path,
                prompt: 'hi',
                onPermissionRequest: (_, _, _) async => true,
              ),
            )
            .toList()
            .timeout(const Duration(seconds: 20));
    final answer = File('${dir.path}/answer.txt');
    expect(answer.existsSync(), isTrue, reason: 'stdin was closed early');
    expect(answer.readAsStringSync(), contains('"behavior":"allow"'));
    expect(events.last.kind, AgentEventKind.completed);
  });

  test(
    'claude input still closes if no result follows the background work',
    () async {
      File('${dir.path}/a.json').writeAsStringSync('$bgStarted\n$result\n');
      File('${dir.path}/b.json').writeAsStringSync('$bgDone\n');
      final exe = await script('quiet.sh', '''
read -r prompt
cat "${dir.path}/a.json"
sleep 0.2
cat "${dir.path}/b.json"
cat > /dev/null
''');
      final events =
          await ClaudeCodeAdapter(
                executablePath: exe,
                environment: baseEnv(),
                inputIdleTimeout: const Duration(milliseconds: 400),
              )
              .runTurn(
                ProviderTurnRequest(
                  conversationId: 'c1',
                  workingDirectory: dir.path,
                  prompt: 'hi',
                  onPermissionRequest: (_, _, _) async => true,
                ),
              )
              .toList()
              .timeout(const Duration(seconds: 10));
      expect(events.last.kind, AgentEventKind.completed);
    },
  );

  // The process has exited but its last output is still in the pipe (here
  // written a moment later by a child that shares it).
  final lateLine = jsonEncode({
    'type': 'item.completed',
    'item': {'type': 'agent_message', 'text': 'LAST'},
  });
  final lateClaude = jsonEncode({
    'type': 'assistant',
    'message': {
      'content': [
        {'type': 'text', 'text': 'LAST'},
      ],
    },
  });
  for (final (name, line) in [('codex', lateLine), ('claude', lateClaude)]) {
    test('$name reads its output to the end before the turn ends', () async {
      File('${dir.path}/late.json').writeAsStringSync('$line\n');
      final exe = await script(
        'late.sh',
        '(sleep 0.5; cat "${dir.path}/late.json") &\nexit 0',
      );
      final events = await adapters()[name]!(exe)
          .runTurn(request())
          .toList()
          .timeout(const Duration(seconds: 20));
      final texts = events.where((e) => e.kind == AgentEventKind.textDelta);
      expect(texts.map((e) => e.text), ['LAST']);
      expect(events.last.kind, AgentEventKind.completed);
    });
  }

  test('a sub-agent\'s text and tool calls are not part of the reply', () {
    final events = ClaudeStreamParser.parseMap('c1', {
      'type': 'assistant',
      'parent_tool_use_id': 'toolu_1',
      'message': {
        'content': [
          {'type': 'text', 'text': 'sub-agent thinking'},
          {'type': 'tool_use', 'id': 't2', 'name': 'Grep', 'input': {}},
        ],
      },
    });
    expect(
      events.where(
        (e) =>
            e.kind == AgentEventKind.textDelta ||
            e.kind == AgentEventKind.toolCall,
      ),
      isEmpty,
    );
    final main = ClaudeStreamParser.parseMap('c1', {
      'type': 'assistant',
      'message': {
        'content': [
          {'type': 'text', 'text': 'reply'},
        ],
      },
    });
    expect(main.single.text, 'reply');
  });
}
