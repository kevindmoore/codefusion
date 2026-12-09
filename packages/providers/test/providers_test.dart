import 'dart:convert';

import 'package:core/core.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

void main() {
  test('ClaudeCodeAdapter parses stream-json init and assistant events', () {
    final initEvent = ClaudeCodeAdapter.parseStreamJsonLine(
      'c1',
      jsonEncode({
        'type': 'system',
        'subtype': 'init',
        'session_id': 'claude-sess-42',
      }),
    );
    expect(initEvent?.kind, AgentEventKind.sessionBound);
    expect(initEvent?.nativeSessionId, 'claude-sess-42');

    final textEvent = ClaudeCodeAdapter.parseStreamJsonLine(
      'c1',
      jsonEncode({
        'type': 'assistant',
        'message': {
          'content': [
            {'type': 'text', 'text': 'Hello from Claude'},
          ],
        },
      }),
    );
    expect(textEvent?.kind, AgentEventKind.textDelta);
    expect(textEvent?.text, 'Hello from Claude');

    final args = ClaudeCodeAdapter.buildArgs(
      const ProviderTurnRequest(
        conversationId: 'c1',
        workingDirectory: '/tmp',
        prompt: 'Fix bug',
        nativeSessionId: 'sess-1',
        model: 'sonnet',
        effort: 'high',
        systemPromptAppend: 'Keep it concise',
      ),
    );
    expect(
      args,
      containsAllInOrder([
        '--permission-mode',
        'acceptEdits',
        '--allowedTools',
        ClaudeCodeAdapter.allowedTools.join(','),
        '--disallowedTools',
        ClaudeCodeAdapter.disallowedTools.join(','),
        '--resume',
        'sess-1',
        '--model',
        'sonnet',
        '--effort',
        'high',
        '--append-system-prompt',
        'Keep it concise',
        '--',
        'Fix bug',
      ]),
    );
    // No pre-approved command may be a bare program prefix like `git *`.
    for (final rule in ClaudeCodeAdapter.allowedTools) {
      expect(rule, isNot(matches(RegExp(r'^Bash\(\w+ \*\)$'))));
    }
  });

  test('effort is validated before it reaches CLI arguments', () {
    const bad = ProviderTurnRequest(
      conversationId: 'c1',
      workingDirectory: '/tmp',
      prompt: 'x',
      effort: 'high\nsandbox_mode="danger-full-access"',
    );
    expect(() => CodexAdapter.buildArgs(bad), throwsArgumentError);
    expect(() => ClaudeCodeAdapter.buildArgs(bad), throwsArgumentError);

    const dashPrompt = ProviderTurnRequest(
      conversationId: 'c1',
      workingDirectory: '/tmp',
      prompt: '--dangerously-skip-permissions',
    );
    final args = ClaudeCodeAdapter.buildArgs(dashPrompt);
    expect(args[args.length - 2], '--');
    expect(args.last, '--dangerously-skip-permissions');
  });

  test('AcpProviderAdapter parses ACP session/update notifications', () {
    final chunk = AcpProviderAdapter.parseAcpNotification('c2', {
      'jsonrpc': '2.0',
      'method': 'session/update',
      'params': {
        'update': {
          'sessionUpdate': 'agent_message_chunk',
          'content': {'type': 'text', 'text': 'ACP chunk'},
        },
      },
    });
    expect(chunk?.kind, AgentEventKind.textDelta);
    expect(chunk?.text, 'ACP chunk');
  });

  test('CodexAdapter parses codex exec JSONL lines', () {
    final bound = CodexAdapter.parseCodexJsonLine(
      'c3',
      jsonEncode({'type': 'thread.started', 'thread_id': 'th-99'}),
    );
    expect(bound?.kind, AgentEventKind.sessionBound);
    expect(bound?.nativeSessionId, 'th-99');

    final codexArgs = CodexAdapter.buildArgs(
      const ProviderTurnRequest(
        conversationId: 'c3',
        workingDirectory: '/tmp',
        prompt: 'Add test',
        model: 'gpt-6.2-sol',
        effort: 'xhigh',
      ),
    );
    expect(
      codexArgs,
      containsAllInOrder([
        'exec',
        '--json',
        '--skip-git-repo-check',
        '--model',
        'gpt-6.2-sol',
        '-c',
        'model_reasoning_effort=xhigh',
        'Add test',
      ]),
    );

    final msg = CodexAdapter.parseCodexJsonLine(
      'c3',
      jsonEncode({
        'type': 'item.completed',
        'item': {'type': 'agent_message', 'text': 'Codex done'},
      }),
    );
    expect(msg?.kind, AgentEventKind.textDelta);
    expect(msg?.text, 'Codex done');
  });

  test('ContextHandoffBuilder includes rules, files, and recent context', () {
    final prompt = ContextHandoffBuilder.buildHandoffPrompt(
      fromProvider: ProviderKind.claudeCode,
      toProvider: ProviderKind.codex,
      conversationTitle: 'Auth Refactor',
      recentMessages: ['User: Fix token refresh'],
      modifiedFiles: ['lib/auth.dart'],
      projectRules: 'Use Signals',
    );
    expect(prompt, contains('claudeCode to codex'));
    expect(prompt, contains('lib/auth.dart'));
    expect(prompt, contains('Use Signals'));
  });

  test('Codex receives turn context in the prompt; bare prompt without it', () {
    const withContext = ProviderTurnRequest(
      conversationId: 'c1',
      workingDirectory: '/tmp',
      prompt: 'fix the bug',
      systemPromptAppend: '# Relevant Persistent Context\n- use signals',
    );
    final args = CodexAdapter.buildArgs(withContext);
    expect(args.last, startsWith('<codefusion-context>\n# Relevant'));
    expect(args.last, endsWith('</codefusion-context>\n\nfix the bug'));

    const bare = ProviderTurnRequest(
      conversationId: 'c1',
      workingDirectory: '/tmp',
      prompt: 'fix the bug',
      systemPromptAppend: '   ',
    );
    expect(CodexAdapter.buildArgs(bare).last, 'fix the bug');
  });

  test(
    'ClaudeCodeAdapter builds interactive permission args and responses',
    () {
      final args = ClaudeCodeAdapter.buildArgs(
        ProviderTurnRequest(
          conversationId: 'c1',
          workingDirectory: '/tmp',
          prompt: 'Run custom script',
          onPermissionRequest: (_, _, _) async => true,
        ),
      );
      expect(
        args,
        containsAllInOrder([
          '-p',
          '--output-format',
          'stream-json',
          '--input-format',
          'stream-json',
          '--permission-prompt-tool',
          'stdio',
        ]),
      );
      expect(args, isNot(contains('Run custom script')));

      final allow = ClaudeCodeAdapter.buildControlResponse(
        requestId: 'req-1',
        approved: true,
        updatedInput: const {'command': 'npm test'},
      );
      final allowResp =
          (allow['response'] as Map)['response'] as Map<String, Object?>;
      expect(allowResp['behavior'], 'allow');
      expect((allowResp['updatedInput'] as Map)['command'], 'npm test');

      final deny = ClaudeCodeAdapter.buildControlResponse(
        requestId: 'req-2',
        approved: false,
      );
      final denyResp =
          (deny['response'] as Map)['response'] as Map<String, Object?>;
      expect(denyResp['behavior'], 'deny');
    },
  );

  test(
    'an answered AskUserQuestion is allowed with the answers in its input',
    () {
      const input = {
        'questions': [
          {
            'question': 'How should I handle deletions?',
            'options': [
              {'label': 'Give me a list'},
            ],
          },
        ],
      };
      final answered = ClaudeCodeAdapter.buildQuestionResponse(
        requestId: 'req-q',
        input: input,
        answers: const {'How should I handle deletions?': 'Give me a list'},
      );
      final reply =
          (answered['response'] as Map)['response'] as Map<String, Object?>;
      expect(reply['behavior'], 'allow');
      final updated = reply['updatedInput'] as Map;
      expect(updated['questions'], input['questions']);
      expect(updated['answers'], {
        'How should I handle deletions?': 'Give me a list',
      });

      // Skipped: the agent is told so, rather than allowed with no answer.
      for (final none in [null, const <String, String>{}]) {
        final skipped = ClaudeCodeAdapter.buildQuestionResponse(
          requestId: 'req-q',
          input: input,
          answers: none,
        );
        final denied =
            (skipped['response'] as Map)['response'] as Map<String, Object?>;
        expect(denied['behavior'], 'deny');
      }
    },
  );

  test(
    'ClaudeCodeAdapter parses tool_result errors and permission_denials',
    () {
      final toolNamesByUseId = <String, String>{};
      final toolInputsByUseId = <String, String>{};
      ClaudeCodeAdapter.parseStreamJsonMap(
        'c1',
        {
          'type': 'assistant',
          'message': {
            'content': [
              {
                'type': 'tool_use',
                'id': 'toolu_123',
                'name': 'Bash',
                'input': {'command': 'npm test'},
              },
            ],
          },
        },
        toolNamesByUseId: toolNamesByUseId,
        toolInputsByUseId: toolInputsByUseId,
      );

      final toolErrEvents = ClaudeCodeAdapter.parseStreamJsonMap(
        'c1',
        {
          'type': 'user',
          'message': {
            'content': [
              {
                'type': 'tool_result',
                'tool_use_id': 'toolu_123',
                'is_error': true,
                'content': 'Command failed with exit code 1',
              },
            ],
          },
        },
        toolNamesByUseId: toolNamesByUseId,
        toolInputsByUseId: toolInputsByUseId,
      );
      expect(toolErrEvents, hasLength(1));
      expect(toolErrEvents.first.kind, AgentEventKind.toolError);
      expect(toolErrEvents.first.toolName, 'Bash');
      expect(toolErrEvents.first.toolInput, '{"command":"npm test"}');
      expect(
        toolErrEvents.first.errorMessage,
        'Command failed with exit code 1',
      );

      final unmappedErr = ClaudeCodeAdapter.parseStreamJsonEvents(
        'c1',
        jsonEncode({
          'type': 'user',
          'message': {
            'content': [
              {
                'type': 'tool_result',
                'tool_use_id': 'toolu_unknown',
                'is_error': true,
                'content': 'Failed',
              },
            ],
          },
        }),
      );
      expect(unmappedErr.single.toolName, isNull);

      final resultEvents = ClaudeCodeAdapter.parseStreamJsonEvents(
        'c1',
        jsonEncode({
          'type': 'result',
          'is_error': true,
          'result': 'Blocked by policy',
          'permission_denials': [
            {
              'tool_name': 'Bash',
              'tool_input': {'command': 'rm -rf build'},
            },
          ],
        }),
      );
      expect(resultEvents, hasLength(2));
      expect(resultEvents[0].kind, AgentEventKind.toolError);
      expect(resultEvents[0].toolName, 'Bash');
      expect(
        resultEvents[0].errorMessage,
        'Permission denied: Bash(rm -rf build)',
      );
      expect(resultEvents[1].kind, AgentEventKind.toolError);
      expect(resultEvents[1].errorMessage, 'Blocked by policy');
    },
  );
}
