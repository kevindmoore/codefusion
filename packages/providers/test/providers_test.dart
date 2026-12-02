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
}
