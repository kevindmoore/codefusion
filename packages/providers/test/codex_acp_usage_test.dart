import 'dart:io';

import 'package:core/core.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

// Captured from `codex exec --json` (codex-cli 0.167.0).
const _turnCompleted =
    '{"type":"turn.completed","usage":{"input_tokens":21657,'
    '"cached_input_tokens":8192,"cache_write_input_tokens":0,'
    '"output_tokens":5,"reasoning_output_tokens":0}}';

UsageSnapshot _usage(AgentEvent? e) {
  expect(e!.kind, AgentEventKind.usage);
  return UsageSnapshot.fromJson(e.usage!);
}

void main() {
  group('Codex', () {
    test('a finished turn reports its prompt and reply tokens', () {
      final usage = _usage(
        CodexAdapter.parseCodexJsonLine(
          'c1',
          _turnCompleted,
          model: 'gpt-6-sol',
          contextWindow: (_) => 272000,
        ),
      );
      expect(usage.contextTokens, 21657 + 5);
      expect(usage.contextWindow, 272000);
      expect(usage.contextFraction, closeTo(0.08, 0.001));
      expect(usage.fiveHour, isNull);
    });

    test('an unknown window still reports the tokens', () {
      final usage = _usage(
        CodexAdapter.parseCodexJsonLine(
          'c1',
          _turnCompleted,
          contextWindow: (_) => null,
        ),
      );
      expect(usage.contextTokens, 21662);
      expect(usage.contextFraction, isNull);
    });

    test('a turn.completed without usage is ignored', () {
      expect(
        CodexAdapter.parseCodexJsonLine('c1', '{"type":"turn.completed"}'),
        isNull,
      );
    });

    test('the window comes from the Codex model list', () async {
      final home = await Directory.systemTemp.createTemp('cf_codex_home');
      addTearDown(() => home.delete(recursive: true));
      File('${home.path}/models_cache.json').writeAsStringSync(
        '{"models":[{"slug":"a","context_window":272000},'
        '{"slug":"b","context_window":500000}]}',
      );
      File(
        '${home.path}/config.toml',
      ).writeAsStringSync('model = "b"\nmodel_reasoning_effort = "medium"\n');
      expect(CodexContextWindow.lookup('a', codexHome: home.path), 272000);
      // No model asked for: Codex uses the one in config.toml.
      expect(CodexContextWindow.lookup(null, codexHome: home.path), 500000);
      expect(CodexContextWindow.lookup('zzz', codexHome: home.path), isNull);
      expect(CodexContextWindow.lookup('a', codexHome: '/nonexistent'), isNull);
    });
  });

  group('ACP (Gemini and other ACP agents)', () {
    Map<String, Object?> update(Map<String, Object?> body) => {
      'jsonrpc': '2.0',
      'method': 'session/update',
      'params': {
        'sessionId': 's1',
        'update': {'sessionUpdate': 'usage_update', ...body},
      },
    };

    test('usage_update gives tokens used and the window', () {
      final usage = _usage(
        AcpProviderAdapter.parseAcpNotification(
          'c1',
          update({'used': 53000, 'size': 1000000}),
        ),
      );
      expect(usage.contextTokens, 53000);
      expect(usage.contextWindow, 1000000);
    });

    test('a usage_update without a number is ignored', () {
      expect(
        AcpProviderAdapter.parseAcpNotification('c1', update({'size': 5})),
        isNull,
      );
    });
  });
}
