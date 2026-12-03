import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:providers/src/provider_adapter.dart';

class CodexAdapter implements AiProviderAdapter {
  CodexAdapter({this.executablePath = 'codex'});

  final String executablePath;
  final Map<String, Process> _running = {};

  @override
  ProviderCapabilities get capabilities => const ProviderCapabilities(
    kind: ProviderKind.codex,
    displayName: 'OpenAI Codex',
    supportsResume: true,
    supportsStreamingTools: true,
    supportsInteractivePermissions: true,
    supportsCancel: true,
    usesLocalSubscription: true,
  );

  @override
  Future<bool> isAvailable() async {
    final res = await Process.run('which', [executablePath], runInShell: false);
    return res.exitCode == 0;
  }

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) {
    final controller = StreamController<AgentEvent>();
    _execute(request, controller);
    return controller.stream;
  }

  static List<String> buildArgs(ProviderTurnRequest request) => <String>[
    'exec',
    '--json',
    '--skip-git-repo-check',
    if (request.model != null) ...['--model', request.model!],
    if (request.validatedEffort != null) ...[
      '-c',
      'model_reasoning_effort=${request.validatedEffort!}',
    ],
    // `codex exec` starts a fresh session every turn and has no
    // system-prompt flag, so context rides in the prompt each time. `--`
    // keeps a prompt that starts with `-` from being parsed as a flag.
    '--',
    request.promptWithContext,
  ];

  Future<void> _execute(
    ProviderTurnRequest request,
    StreamController<AgentEvent> controller,
  ) async {
    try {
      final args = buildArgs(request);

      final process = await Process.start(
        executablePath,
        args,
        workingDirectory: request.workingDirectory,
        runInShell: false,
      );
      _running[request.conversationId] = process;
      await process.stdin.close();

      final stderrBuf = StringBuffer();
      process.stderr.transform(utf8.decoder).listen(stderrBuf.write);

      process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            final event = parseCodexJsonLine(request.conversationId, line);
            if (event != null && !controller.isClosed) {
              controller.add(event);
            }
          });

      final code = await process.exitCode;
      _running.remove(request.conversationId);
      if (!controller.isClosed) {
        final errText = stderrBuf.toString().trim();
        controller.add(
          AgentEvent(
            conversationId: request.conversationId,
            kind: code == 0 ? AgentEventKind.completed : AgentEventKind.failed,
            errorMessage: code == 0
                ? null
                : (errText.isNotEmpty
                      ? errText
                      : 'Codex exited with code $code'),
          ),
        );
        await controller.close();
      }
    } catch (e) {
      if (!controller.isClosed) {
        controller.add(
          AgentEvent(
            conversationId: request.conversationId,
            kind: AgentEventKind.failed,
            errorMessage: e.toString(),
          ),
        );
        await controller.close();
      }
    }
  }

  static AgentEvent? parseCodexJsonLine(String conversationId, String line) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('{')) return null;
    try {
      final json = (jsonDecode(trimmed) as Map).cast<String, Object?>();
      final type = json['type'] as String?;
      if (type == 'thread.started') {
        return AgentEvent(
          conversationId: conversationId,
          kind: AgentEventKind.sessionBound,
          nativeSessionId: json['thread_id'] as String?,
        );
      }
      if (type == 'item.completed') {
        final item = (json['item'] as Map?)?.cast<String, Object?>();
        if (item?['type'] == 'agent_message') {
          return AgentEvent(
            conversationId: conversationId,
            kind: AgentEventKind.textDelta,
            text: item?['text'] as String? ?? '',
          );
        }
        if (item?['type'] == 'command_execution') {
          return AgentEvent(
            conversationId: conversationId,
            kind: AgentEventKind.toolCall,
            toolName: 'command_execution',
            toolInput: item?['command'] as String?,
          );
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  @override
  Future<void> cancel(String conversationId) async {
    _running.remove(conversationId)?.kill(ProcessSignal.sigterm);
  }
}
