import 'package:providers/providers.dart';
import 'package:test/test.dart';

void main() {
  Map<String, Object?> tasks(List<String> ids) => {
    'type': 'system',
    'subtype': 'background_tasks_changed',
    'tasks': [
      for (final id in ids) {'task_id': id},
    ],
  };
  const result = {'type': 'result', 'subtype': 'success'};

  test('a plain run closes at its result', () {
    final l = ClaudeInputLifetime();
    expect(l.onMessage({'type': 'assistant'}), isFalse);
    expect(l.onMessage(result), isTrue);
  });

  test('a result while background work runs keeps the input open', () {
    final l = ClaudeInputLifetime();
    l.onMessage(tasks(['b1']));
    expect(l.onMessage(result), isFalse);
    expect(l.idleCloseAllowed, isFalse, reason: 'the task still runs');

    // The task ends; Claude resumes and finishes with another result.
    l.onMessage(tasks([]));
    expect(l.idleCloseAllowed, isTrue);
    expect(l.onMessage(result), isTrue);
  });

  test('task_started and task_notification are tracked too', () {
    final l = ClaudeInputLifetime();
    l.onMessage({
      'type': 'system',
      'subtype': 'task_started',
      'task_id': 'b1',
      'is_backgrounded': true,
    });
    expect(l.onMessage(result), isFalse);
    l.onMessage({
      'type': 'system',
      'subtype': 'task_notification',
      'task_id': 'b1',
      'status': 'completed',
    });
    expect(l.onMessage(result), isTrue);
  });

  test('an open prompt blocks closing', () {
    final l = ClaudeInputLifetime()..promptOpened();
    expect(l.onMessage(result), isFalse);
    expect(l.idleCloseAllowed, isFalse);
    l.promptClosed();
    expect(l.idleCloseAllowed, isTrue);
  });

  test(
    'backgrounded Bash tool_use keeps stdin open until notification + result',
    () {
      final l = ClaudeInputLifetime();
      // Assistant launches a background Bash command.
      expect(
        l.onMessage({
          'type': 'assistant',
          'message': {
            'content': [
              {
                'type': 'tool_use',
                'id': 'toolu_bg1',
                'name': 'Bash',
                'input': {'command': 'watch.sh', 'run_in_background': true},
              },
            ],
          },
        }),
        isFalse,
      );
      // Tool result returns the real backgroundTaskId.
      l.onMessage({
        'type': 'user',
        'message': {
          'content': [
            {'type': 'tool_result', 'tool_use_id': 'toolu_bg1'},
          ],
        },
        'tool_use_result': {'backgroundTaskId': 'bg_42', 'isAsync': true},
      });
      // First result must NOT close stdin while bg_42 is running.
      expect(l.onMessage(result), isFalse);
      expect(l.idleCloseAllowed, isFalse);

      // Background task finishes and Claude resumes with a new assistant turn.
      l.onMessage({
        'type': 'system',
        'subtype': 'task_notification',
        'task_id': 'bg_42',
      });
      l.onMessage({'type': 'assistant'});
      expect(l.sawResult, isFalse);
      expect(l.idleCloseAllowed, isFalse);

      // Final result closes stdin.
      expect(l.onMessage(result), isTrue);
    },
  );
}
