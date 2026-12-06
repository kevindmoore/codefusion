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

  for (final MapEntry(key: name, value: make) in adapters().entries) {
    test('$name never passes paid API keys to its process', () async {
      final exe = await script('env.sh', r'/usr/bin/env > "$CF_ENV_OUT"');
      await make(exe).runTurn(request()).toList();
      final env = File('${dir.path}/env.txt').readAsStringSync();
      expect(env, contains('KEEP_ME=yes'));
      for (final key in ProviderEnvironment.paidApiKeys) {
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
