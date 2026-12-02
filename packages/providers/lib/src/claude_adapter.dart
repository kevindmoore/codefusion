import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:providers/src/provider_adapter.dart';

class ClaudeCodeAdapter implements AiProviderAdapter {
  ClaudeCodeAdapter({String? executablePath})
    : executablePath = executablePath ?? _resolveDefaultExecutable();

  final String executablePath;
  final Map<String, Process> _running = {};

  static String _resolveDefaultExecutable() {
    final home = Platform.environment['HOME'] ?? '';
    final local = '$home/.local/bin/claude';
    return File(local).existsSync() ? local : 'claude';
  }

  @override
  ProviderCapabilities get capabilities => const ProviderCapabilities(
    kind: ProviderKind.claudeCode,
    displayName: 'Claude Code',
    supportsResume: true,
    supportsStreamingTools: true,
    supportsInteractivePermissions: true,
    supportsCancel: true,
    usesLocalSubscription: true,
  );

  @override
  Future<bool> isAvailable() async {
    if (executablePath.contains('/')) {
      return File(executablePath).existsSync();
    }
    final res = await Process.run('which', [executablePath], runInShell: false);
    return res.exitCode == 0;
  }

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) {
    final controller = StreamController<AgentEvent>();
    _execute(request, controller);
    return controller.stream;
  }

  Future<void> _execute(
    ProviderTurnRequest request,
    StreamController<AgentEvent> controller,
  ) async {
    try {
      final args = <String>[
        '-p',
        '--output-format',
        'stream-json',
        '--verbose',
        if (request.nativeSessionId != null) ...[
          '--resume',
          request.nativeSessionId!,
        ],
        if (request.model != null) ...['--model', request.model!],
        if (request.effort != null) ...['--effort', request.effort!],
        if (request.systemPromptAppend != null) ...[
          '--append-system-prompt',
          request.systemPromptAppend!,
        ],
        request.prompt,
      ];

      // Preserve subscription OAuth; do not silently switch to paid API keys.
      final env = Map<String, String>.from(Platform.environment)
        ..remove('ANTHROPIC_API_KEY');

      final process = await Process.start(
        executablePath,
        args,
        workingDirectory: request.workingDirectory,
        environment: env,
        runInShell: false,
      );
      _running[request.conversationId] = process;
      await process.stdin.close();

      process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            final event = parseStreamJsonLine(request.conversationId, line);
            if (event != null && !controller.isClosed) {
              controller.add(event);
            }
          });

      final stderrBuf = StringBuffer();
      process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(stderrBuf.writeln);

      final code = await process.exitCode;
      _running.remove(request.conversationId);

      if (!controller.isClosed) {
        if (code == 0) {
          controller.add(
            AgentEvent(
              conversationId: request.conversationId,
              kind: AgentEventKind.completed,
            ),
          );
        } else {
          controller.add(
            AgentEvent(
              conversationId: request.conversationId,
              kind: AgentEventKind.failed,
              errorMessage: stderrBuf.toString().trim().isEmpty
                  ? 'Claude exited with code $code'
                  : stderrBuf.toString().trim(),
            ),
          );
        }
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

  static AgentEvent? parseStreamJsonLine(String conversationId, String line) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('{')) return null;
    try {
      final json = (jsonDecode(trimmed) as Map).cast<String, Object?>();
      final type = json['type'] as String?;
      final subtype = json['subtype'] as String?;

      if (type == 'system' && subtype == 'init') {
        final sessionId = json['session_id'] as String?;
        if (sessionId != null) {
          return AgentEvent(
            conversationId: conversationId,
            kind: AgentEventKind.sessionBound,
            nativeSessionId: sessionId,
          );
        }
      }

      if (type == 'assistant') {
        final message = (json['message'] as Map?)?.cast<String, Object?>();
        final content = (message?['content'] as List?) ?? const [];
        for (final item in content) {
          if (item is Map) {
            final itemType = item['type'] as String?;
            if (itemType == 'text') {
              return AgentEvent(
                conversationId: conversationId,
                kind: AgentEventKind.textDelta,
                text: item['text'] as String? ?? '',
              );
            }
            if (itemType == 'tool_use') {
              return AgentEvent(
                conversationId: conversationId,
                kind: AgentEventKind.toolCall,
                toolName: item['name'] as String? ?? 'tool',
                toolInput: jsonEncode(item['input'] ?? const {}),
              );
            }
          }
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  @override
  Future<void> cancel(String conversationId) async {
    final proc = _running.remove(conversationId);
    proc?.kill(ProcessSignal.sigterm);
  }
}
