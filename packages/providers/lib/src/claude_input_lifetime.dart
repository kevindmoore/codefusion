/// Decides when Claude's stdin can be closed, which ends the run.
///
/// Claude reports `result` when it finishes answering, but that is not
/// always the end: if it started background work (a backgrounded Bash
/// command, a background agent), it resumes when that work finishes and
/// keeps calling tools. Its permission requests travel over stdin, so
/// closing stdin at the first `result` made every later request fail with
/// "Tool permission request failed: AbortError: Stream closed", and the
/// agent gave up on those steps.
///
/// So stdin closes at a `result` only when no background task is running.
/// Otherwise it waits for the `result` Claude sends after the tasks finish.
/// As a fallback, a run that has reported a result, has no background
/// tasks and no unanswered prompts, and has been silent for [idleTimeout]
/// is closed too, so a run can never hang open.
class ClaudeInputLifetime {
  ClaudeInputLifetime({this.idleTimeout = const Duration(seconds: 60)});

  final Duration idleTimeout;

  final _tasks = <String>{};
  final _pendingToolUseIds = <String>{};

  /// Tools that stop a background task, and the input naming the task.
  static const _stopTools = {
    'TaskStop': 'task_id',
    'KillShell': 'shell_id',
    'KillBash': 'shell_id',
  };

  /// The task each pending stop-tool call (by tool_use id) stops.
  final _stopsByToolUseId = <String, String>{};
  var _sawResult = false;
  var _openPrompts = 0;

  /// Background tasks Claude says are running.
  Set<String> get backgroundTasks => Set.unmodifiable(_tasks);

  /// Whether a `result` has arrived since the run started.
  bool get sawResult => _sawResult;

  /// Feeds one message from Claude's stdout. Returns true when stdin
  /// should be closed now.
  bool onMessage(Map<String, Object?> message) {
    switch (message['type']) {
      case 'assistant':
        // Claude is actively generating (including after a background task
        // woke it up), so any earlier `result` is no longer the end of the run.
        _sawResult = false;
        final msg = message['message'];
        final content = msg is Map ? msg['content'] : null;
        if (content is List) {
          for (final block in content) {
            if (block is! Map || block['type'] != 'tool_use') continue;
            final input = block['input'];
            final stopKey = _stopTools[block['name']];
            if (stopKey != null && input is Map) {
              final target = input[stopKey] ?? input['task_id'];
              final id = block['id'];
              if (id is String && target is String && target.isNotEmpty) {
                _stopsByToolUseId[id] = target;
              }
              continue;
            }
            if (input is Map && input['run_in_background'] == true) {
              final id = block['id'];
              if (id is String && id.isNotEmpty) {
                _tasks.add(id);
                _pendingToolUseIds.add(id);
              }
            }
          }
        }
        return false;
      case 'user':
        final content = (message['message'] is Map)
            ? (message['message'] as Map)['content']
            : null;
        // A stopped task (TaskStop / KillShell) is over. Claude may send no
        // task_notification for it, and waiting for one kept the turn open
        // forever.
        if (content is List) {
          for (final block in content) {
            if (block is! Map || block['tool_use_id'] is! String) continue;
            final stopped = _stopsByToolUseId.remove(block['tool_use_id']);
            if (stopped != null && block['is_error'] != true) {
              _tasks.remove(stopped);
            }
          }
        }
        // When a backgrounded tool returns its real task id, replace the
        // temporary tool_use id so `task_notification` removes the exact id.
        // Only `backgroundTaskId` / `isAsync` mean a task started: the
        // results of TaskStop and TaskOutput carry a `task_id` too, and
        // counting those re-added a task that had just been stopped.
        final toolResult = message['tool_use_result'];
        if (toolResult is Map) {
          final async = toolResult['isAsync'] == true;
          final taskId =
              toolResult['backgroundTaskId'] ??
              (async ? toolResult['task_id'] : null);
          final isAsync = async || taskId is String;
          if (isAsync) {
            if (content is List) {
              for (final block in content) {
                if (block is Map && block['tool_use_id'] is String) {
                  final toolUseId = block['tool_use_id'] as String;
                  if (_pendingToolUseIds.remove(toolUseId)) {
                    _tasks.remove(toolUseId);
                  }
                }
              }
            }
            if (taskId is String && taskId.isNotEmpty) {
              _tasks.add(taskId);
            }
          }
        }
        return false;
      case 'system':
        switch (message['subtype']) {
          case 'background_tasks_changed':
            _tasks
              ..clear()
              ..addAll([
                for (final t in (message['tasks'] as List? ?? const []))
                  if (t is Map) '${t['task_id'] ?? t['run_id'] ?? t}',
              ]);
            _pendingToolUseIds.clear();
          case 'task_started':
            final id = message['task_id'];
            if (id is String &&
                id.isNotEmpty &&
                message['is_backgrounded'] != false) {
              final toolUseId = message['tool_use_id'];
              if (toolUseId is String && _pendingToolUseIds.remove(toolUseId)) {
                _tasks.remove(toolUseId);
              }
              _tasks.add(id);
            }
          case 'task_notification':
            final id = message['task_id'];
            if (id is String) _tasks.remove(id);
            final toolUseId = message['tool_use_id'];
            if (toolUseId is String) {
              _tasks.remove(toolUseId);
              _pendingToolUseIds.remove(toolUseId);
            }
        }
        return false;
      case 'result':
        _sawResult = true;
        return _tasks.isEmpty && _openPrompts == 0;
    }
    return false;
  }

  /// A permission or question prompt was sent to the user.
  void promptOpened() => _openPrompts++;

  /// That prompt was answered (or abandoned).
  void promptClosed() {
    if (_openPrompts > 0) _openPrompts--;
  }

  /// Whether a quiet run may be closed by the idle fallback.
  bool get idleCloseAllowed =>
      _sawResult && _tasks.isEmpty && _openPrompts == 0;
}
