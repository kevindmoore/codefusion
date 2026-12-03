import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:providers/src/provider_adapter.dart';

/// Shared Agent Client Protocol (ACP v1) stdio JSON-RPC adapter.
/// Powers Antigravity (`agy acp`) and OpenCode (`opencode acp`).
class AcpProviderAdapter implements AiProviderAdapter {
  AcpProviderAdapter({
    required this.kind,
    required this.displayName,
    required this.executablePath,
    this.arguments = const ['acp'],
  });

  final ProviderKind kind;
  final String displayName;
  final String executablePath;
  final List<String> arguments;

  final Map<String, Process> _running = {};
  final Map<String, String> _activeSessions = {};

  @override
  ProviderCapabilities get capabilities => ProviderCapabilities(
    kind: kind,
    displayName: displayName,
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
      final process = await Process.start(
        executablePath,
        arguments,
        workingDirectory: request.workingDirectory,
        runInShell: false,
      );
      _running[request.conversationId] = process;

      var rpcId = 1;
      final pending = <int, Completer<Map<String, Object?>>>{};
      final stderrBuf = StringBuffer();

      process.stderr.transform(utf8.decoder).listen((chunk) {
        if (stderrBuf.length < 2048) {
          stderrBuf.write(chunk);
        }
      });

      unawaited(
        process.exitCode.then((code) {
          if (pending.isEmpty) return;
          final errDetail = stderrBuf.toString().trim();
          final msg = errDetail.isEmpty
              ? 'ACP process exited with code $code'
              : 'ACP process exited with code $code: $errDetail';
          for (final completer in pending.values.toList()) {
            if (!completer.isCompleted) {
              completer.completeError(StateError(msg));
            }
          }
          pending.clear();
        }),
      );

      void sendRpc(String method, Map<String, Object?> params, {int? id}) {
        process.stdin.writeln(
          jsonEncode({
            'jsonrpc': '2.0',
            'id': ?id,
            'method': method,
            'params': params,
          }),
        );
      }

      Future<Map<String, Object?>> callRpc(
        String method,
        Map<String, Object?> params,
      ) {
        final id = rpcId++;
        final completer = Completer<Map<String, Object?>>();
        pending[id] = completer;
        sendRpc(method, params, id: id);
        return completer.future;
      }

      process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            final trimmed = line.trim();
            if (!trimmed.startsWith('{')) return;
            try {
              final msg = (jsonDecode(trimmed) as Map).cast<String, Object?>();
              final id = msg['id'];
              if (id is int && pending.containsKey(id)) {
                final completer = pending.remove(id)!;
                if (msg.containsKey('error')) {
                  completer.completeError(StateError(jsonEncode(msg['error'])));
                } else {
                  completer.complete(
                    (msg['result'] as Map?)?.cast<String, Object?>() ??
                        const {},
                  );
                }
                return;
              }

              if (id != null && msg['method'] == 'session/request_permission') {
                unawaited(() async {
                  final params =
                      (msg['params'] as Map?)?.cast<String, Object?>() ??
                      const {};
                  final toolCall =
                      (params['toolCall'] as Map?)?.cast<String, Object?>() ??
                      const {};
                  final toolName = (toolCall['title'] as String?) ?? 'Tool';
                  final rawInput = toolCall['rawInput'];
                  final detail = rawInput is Map
                      ? ((rawInput['command'] ??
                                    rawInput['path'] ??
                                    rawInput['file_path'])
                                as String?) ??
                            toolName
                      : toolName;
                  final reqId =
                      'acp-perm-$id-${DateTime.now().microsecondsSinceEpoch}';
                  if (!controller.isClosed) {
                    controller.add(
                      AgentEvent(
                        conversationId: request.conversationId,
                        kind: AgentEventKind.permissionRequest,
                        requestId: reqId,
                        toolName: toolName,
                        toolInput: detail,
                      ),
                    );
                  }
                  final approved =
                      await (request.onPermissionRequest?.call(
                            reqId,
                            toolName,
                            detail,
                          ) ??
                          Future.value(false));
                  final options = (params['options'] as List?) ?? const [];
                  String? chosenOptionId;
                  for (final opt in options) {
                    if (opt is Map) {
                      final kind = opt['kind'] as String? ?? '';
                      if ((approved && kind.startsWith('allow')) ||
                          (!approved && kind.startsWith('reject'))) {
                        chosenOptionId = opt['optionId'] as String?;
                        break;
                      }
                    }
                  }
                  process.stdin.writeln(
                    jsonEncode({
                      'jsonrpc': '2.0',
                      'id': id,
                      'result': {
                        'outcome': chosenOptionId != null
                            ? {
                                'outcome': 'selected',
                                'optionId': chosenOptionId,
                              }
                            : {'outcome': 'cancelled'},
                      },
                    }),
                  );
                }());
                return;
              }

              final event = parseAcpNotification(request.conversationId, msg);
              if (event != null && !controller.isClosed) {
                controller.add(event);
              }
            } catch (_) {}
          });

      await callRpc('initialize', {
        'protocolVersion': 1,
        'clientInfo': {'name': 'codefusion', 'version': '0.1.0'},
      });

      String? sessionId;
      if (request.nativeSessionId != null) {
        try {
          await callRpc('session/load', {
            'sessionId': request.nativeSessionId!,
            'cwd': request.workingDirectory,
            'mcpServers': const <Object?>[],
          });
          sessionId = request.nativeSessionId;
        } catch (_) {
          // Fall back to a fresh session if the previous ACP session cannot be loaded.
          sessionId = null;
        }
      }
      final resumed = sessionId != null;
      sessionId ??=
          (await callRpc('session/new', {
                'cwd': request.workingDirectory,
                'mcpServers': const <Object?>[],
              }))['sessionId']
              as String?;

      if (sessionId != null) {
        _activeSessions[request.conversationId] = sessionId;
        controller.add(
          AgentEvent(
            conversationId: request.conversationId,
            kind: AgentEventKind.sessionBound,
            nativeSessionId: sessionId,
          ),
        );

        await _configureSession(callRpc, sessionId, request);

        await callRpc('session/prompt', {
          'sessionId': sessionId,
          'prompt': [
            // ACP has no system-prompt field; attach context once per
            // session so resumed turns don't repeat it in history.
            {
              'type': 'text',
              'text': resumed ? request.prompt : request.promptWithContext,
            },
          ],
        });
      }

      if (!controller.isClosed) {
        controller.add(
          AgentEvent(
            conversationId: request.conversationId,
            kind: AgentEventKind.completed,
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
    } finally {
      _running.remove(request.conversationId)?.kill(ProcessSignal.sigterm);
    }
  }

  Future<void> _configureSession(
    Future<Map<String, Object?>> Function(
      String method,
      Map<String, Object?> params,
    )
    callRpc,
    String sessionId,
    ProviderTurnRequest request,
  ) async {
    if (request.model != null) {
      try {
        await callRpc('session/set_config_option', {
          'sessionId': sessionId,
          'configId': 'model',
          'value': request.model!,
        });
      } catch (_) {
        try {
          await callRpc('session/set_model', {
            'sessionId': sessionId,
            'modelId': request.model!,
          });
        } catch (_) {}
      }
    }
    if (request.effort != null) {
      try {
        await callRpc('session/set_config_option', {
          'sessionId': sessionId,
          'configId': 'thought_level',
          'value': request.effort!,
        });
      } catch (_) {}
    }
  }

  static AgentEvent? parseAcpNotification(
    String conversationId,
    Map<String, Object?> msg,
  ) {
    final method = msg['method'] as String?;
    if (method != 'session/update') return null;
    final params = (msg['params'] as Map?)?.cast<String, Object?>();
    final update = (params?['update'] as Map?)?.cast<String, Object?>();
    final kind = update?['sessionUpdate'] as String?;
    if (kind == 'agent_message_chunk') {
      final content = (update?['content'] as Map?)?.cast<String, Object?>();
      final text = content?['text'] as String?;
      if (text != null) {
        return AgentEvent(
          conversationId: conversationId,
          kind: AgentEventKind.textDelta,
          text: text,
        );
      }
    } else if (kind == 'tool_call') {
      return AgentEvent(
        conversationId: conversationId,
        kind: AgentEventKind.toolCall,
        toolName: update?['title'] as String? ?? 'tool',
      );
    }
    return null;
  }

  @override
  Future<void> cancel(String conversationId) async {
    final proc = _running[conversationId];
    final sessionId = _activeSessions[conversationId];
    if (proc != null && sessionId != null) {
      proc.stdin.writeln(
        jsonEncode({
          'jsonrpc': '2.0',
          'method': 'session/cancel',
          'params': {'sessionId': sessionId},
        }),
      );
    }
    _running.remove(conversationId)?.kill(ProcessSignal.sigterm);
  }
}
