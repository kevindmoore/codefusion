import 'dart:io';

import 'package:core/core.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

/// Runs the real `claude` CLI (one Haiku turn per test, on the local
/// subscription). Opt in with `CODEFUSION_LIVE_CLAUDE=1`.
void main() {
  final enabled = Platform.environment['CODEFUSION_LIVE_CLAUDE'] == '1';

  Future<({List<String> asked, List<AgentEvent> events})> run(
    String command, {
    required List<String> protectedRules,
  }) async {
    final dir = await Directory.systemTemp.createTemp('cf-live-');
    addTearDown(() => dir.delete(recursive: true));
    final asked = <String>[];
    final events = await ClaudeCodeAdapter()
        .runTurn(
          ProviderTurnRequest(
            conversationId: 'live',
            workingDirectory: dir.path,
            prompt:
                'Run exactly this bash command once, nothing else, then '
                'stop: $command',
            model: 'haiku',
            protectedRules: protectedRules,
            onPermissionRequest: (_, toolName, desc) async {
              asked.add(desc);
              return false;
            },
          ),
        )
        .toList();
    return (asked: asked, events: events);
  }

  test(
    'a deny rule from the user settings now reaches CodeFusion as a prompt',
    () async {
      final r = await run('python3 -c "print(41+1)"', protectedRules: []);
      expect(r.asked, isNotEmpty, reason: 'expected a can_use_tool prompt');
      expect(r.asked.first, contains('python3 -c'));
    },
    skip: enabled ? false : 'set CODEFUSION_LIVE_CLAUDE=1',
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'a protected rule is refused without a prompt',
    () async {
      final r = await run(
        'echo codefusion-protected-probe',
        protectedRules: ['Bash(echo codefusion-protected-probe*)'],
      );
      expect(r.asked, isEmpty);
      expect(
        r.events.where(
          (e) =>
              e.kind == AgentEventKind.toolError &&
              (e.toolInput ?? e.errorMessage ?? '').contains(
                'codefusion-protected-probe',
              ),
        ),
        isNotEmpty,
        reason: 'expected a permission denial for the protected command',
      );
    },
    skip: enabled ? false : 'set CODEFUSION_LIVE_CLAUDE=1',
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'a prompt after background work finishes is answered, not "Stream closed"',
    () async {
      final dir = await Directory.systemTemp.createTemp('cf-live-bg-');
      addTearDown(() => dir.delete(recursive: true));
      final asked = <String>[];
      final events = await ClaudeCodeAdapter()
          .runTurn(
            ProviderTurnRequest(
              conversationId: 'live-bg',
              workingDirectory: dir.path,
              model: 'haiku',
              // As in the app: settings deny rules become prompts.
              protectedRules: const [],
              prompt:
                  'Step 1: start `sleep 5 && echo bg-finished` with the Bash '
                  'tool and run_in_background set to true. Then reply '
                  '"started" and end your turn without waiting. When you are '
                  'later told the background command finished, run '
                  '`python3 -c "print(41+1)"` with Bash.',
              onPermissionRequest: (_, _, desc) async {
                asked.add(desc);
                return true;
              },
            ),
          )
          .toList()
          .timeout(const Duration(minutes: 2));
      final errors = [
        for (final e in events)
          if (e.kind == AgentEventKind.toolError) e.text ?? e.errorMessage,
      ];
      expect(
        errors.where((e) => '$e'.contains('Stream closed')),
        isEmpty,
        reason: '$errors',
      );
      expect(asked.any((d) => d.contains("python3")), isTrue, reason: "$asked");
      expect(errors, isEmpty);
    },
    skip: enabled ? false : 'set CODEFUSION_LIVE_CLAUDE=1',
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
