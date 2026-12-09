import 'dart:io';

import 'package:core/core.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

void main() {
  test(
    'AcpAdapter suppresses replayed session/update events during session/load',
    () async {
      final dir = Directory.systemTemp.createTempSync('cf_acp_replay_');
      addTearDown(() => dir.deleteSync(recursive: true));

      // A tiny fake ACP server that replays old messages & tool calls during
      // session/load, then emits the live reply during session/prompt.
      final server = File('${dir.path}/fake_acp.dart')
        ..writeAsStringSync(r'''
import 'dart:convert';
import 'dart:io';

void emit(Map<String, Object?> msg) => stdout.writeln(jsonEncode(msg));

void main() {
  stdin.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
    final msg = (jsonDecode(line) as Map).cast<String, Object?>();
    final id = msg['id'];
    final method = msg['method'];
    if (method == 'initialize') {
      emit({'jsonrpc': '2.0', 'id': id, 'result': {}});
    } else if (method == 'session/load') {
      // Replay previous turn history before responding to session/load.
      emit({
        'jsonrpc': '2.0',
        'method': 'session/update',
        'params': {
          'update': {
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': 'OLD REPLAYED ANSWER'},
          },
        },
      });
      emit({
        'jsonrpc': '2.0',
        'method': 'session/update',
        'params': {
          'update': {
            'sessionUpdate': 'tool_call',
            'title': 'OldBash',
            'rawInput': {'command': 'echo old'},
          },
        },
      });
      emit({'jsonrpc': '2.0', 'id': id, 'result': {}});
      // Some agents keep replaying after answering session/load.
      emit({
        'jsonrpc': '2.0',
        'method': 'session/update',
        'params': {
          'update': {
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': 'LATE REPLAYED ANSWER'},
          },
        },
      });
    } else if (method == 'session/prompt') {
      emit({
        'jsonrpc': '2.0',
        'method': 'session/update',
        'params': {
          'update': {
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': 'FRESH LIVE ANSWER'},
          },
        },
      });
      emit({'jsonrpc': '2.0', 'id': id, 'result': {}});
    } else if (id != null) {
      emit({'jsonrpc': '2.0', 'id': id, 'result': {}});
    }
  });
}
''');

      final adapter = AcpProviderAdapter(
        kind: ProviderKind.antigravity,
        displayName: 'Fake ACP',
        executablePath: Platform.resolvedExecutable,
        arguments: [server.path],
      );

      final events = await adapter
          .runTurn(
            ProviderTurnRequest(
              conversationId: 'c1',
              workingDirectory: dir.path,
              prompt: 'New question',
              nativeSessionId: 'sess-123',
            ),
          )
          .toList();

      final texts = events
          .where((e) => e.kind == AgentEventKind.textDelta)
          .map((e) => e.text ?? '')
          .join();
      final tools = events
          .where((e) => e.kind == AgentEventKind.toolCall)
          .map((e) => e.toolName ?? '')
          .toList();

      expect(texts, 'FRESH LIVE ANSWER');
      expect(texts, isNot(contains('OLD REPLAYED ANSWER')));
      expect(texts, isNot(contains('LATE REPLAYED ANSWER')));
      expect(tools, isEmpty);
      expect(events.last.kind, AgentEventKind.completed);
    },
  );
}
