import 'dart:convert';

import 'package:core/core.dart';
import 'package:providers/providers.dart';
import 'package:providers/src/acp_permission_input.dart';
import 'package:test/test.dart';

// Frames captured from `agy acp` 1.5.25. The run_command title here is a
// summary, unlike the captured one, to show the command comes from rawInput.
const _runCommand = {
  'sessionUpdate': 'tool_call',
  'toolCallId': 'call_1',
  'name': 'run_command',
  'status': 'pending',
  'kind': 'execute',
  'title': 'Create probe marker file',
  'rawInput': {
    'CommandLine': 'touch cf_probe_marker.txt',
    'WaitMsBeforeAsync': 5000,
    'toolSummary': 'Create probe marker file',
  },
};

const _writeFile = {
  'sessionUpdate': 'tool_call',
  'toolCallId': 'call_2',
  'name': 'write_file',
  'status': 'pending',
  'kind': 'edit',
  'title': 'File notes/hello.txt',
  'locations': [
    {'path': '/private/var/proj/notes/hello.txt'},
  ],
  'rawInput': {'Content': 'hi', 'Path': '/var/proj/notes/hello.txt'},
};

const _denied = {
  'sessionUpdate': 'tool_call_update',
  'toolCallId': 'call_1',
  'name': 'run_command',
  'status': 'failed',
  'kind': 'execute',
  'title': 'touch cf_probe_marker.txt',
  'rawInput': {'CommandLine': 'touch cf_probe_marker.txt'},
  'rawOutput':
      'permission check failed for unsandboxed "touch cf_probe_marker.txt": '
      'user denied permission to run command:\ntouch cf_probe_marker.txt\n'
      'Do not attempt to circumvent this denial.',
};

Map<String, Object?> _notification(Map<String, Object?> update) => {
  'jsonrpc': '2.0',
  'method': 'session/update',
  'params': {'sessionId': 's1', 'update': update},
};

Map<String, Object?> _json(String? s) =>
    (jsonDecode(s!) as Map).cast<String, Object?>();

void main() {
  test('run_command asks as Bash with CommandLine, not the title', () {
    final r = AcpPermissionInput.fromToolCall(_runCommand);
    expect(r.toolName, 'Bash');
    expect(_json(r.description), {'command': 'touch cf_probe_marker.txt'});
  });

  test('write_file asks as an Edit of its Path', () {
    final r = AcpPermissionInput.fromToolCall(_writeFile);
    expect(r.toolName, 'Edit');
    expect(_json(r.description), {'file_path': '/var/proj/notes/hello.txt'});
  });

  test('a tool call shows in the chat like a Claude one', () {
    final e = AcpProviderAdapter.parseAcpNotification(
      'c1',
      _notification(_writeFile),
    )!;
    expect(e.kind, AgentEventKind.toolCall);
    expect(e.toolName, 'Edit');
    expect(_json(e.toolInput)['file_path'], '/var/proj/notes/hello.txt');
  });

  test('a denied tool becomes a Permission denied error, not silence', () {
    final e = AcpProviderAdapter.parseAcpNotification(
      'c1',
      _notification(_denied),
    )!;
    expect(e.kind, AgentEventKind.toolError);
    expect(e.toolName, 'Bash');
    expect(
      e.errorMessage,
      'Permission denied in CodeFusion: permission check failed for '
      'unsandboxed "touch cf_probe_marker.txt": user denied permission to run '
      'command:',
    );
  });

  test('another failure keeps its own first line', () {
    final e = AcpProviderAdapter.parseAcpNotification(
      'c1',
      _notification({
        ..._denied,
        'rawOutput': {'output': 'Command exited with code 2.\n\nboom'},
      }),
    )!;
    expect(e.errorMessage, 'Command exited with code 2.');
  });

  test('progress updates that did not fail are ignored', () {
    final e = AcpProviderAdapter.parseAcpNotification(
      'c1',
      _notification({..._denied, 'status': 'in_progress'}),
    );
    expect(e, isNull);
  });
}
