import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:core/io.dart';
import 'package:providers/src/acp_agent_setup.dart';
import 'package:providers/src/acp_permission_answer.dart';
import 'package:providers/src/acp_permission_input.dart';
import 'package:providers/src/provider_adapter.dart';
import 'package:providers/src/provider_environment.dart';
import 'package:providers/src/turn_process_registry.dart';

/// Shared Agent Client Protocol (ACP v1) stdio JSON-RPC adapter.
/// Powers Antigravity (`agy acp`), OpenCode (`opencode acp`) and Grok
/// (`grok agent stdio`).
class AcpProviderAdapter implements AiProviderAdapter, SlashCommandSource {
  AcpProviderAdapter({
    required this.kind,
    required this.displayName,
    required this.executablePath,
    this.arguments = const ['acp'],
    this.environment,
    this.setup = const AcpAgentSetup(),
  });

  final ProviderKind kind;
  final String displayName;
  final String executablePath;
  final List<String> arguments;

  /// Replaces the Host's environment as the base the child's is built from
  /// (tests); paid API keys are removed either way.
  final Map<String, String>? environment;

  /// What this agent needs beyond the shared protocol.
  final AcpAgentSetup setup;

  final _processes = TurnProcessRegistry();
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
  Future<bool> isAvailable() async =>
      _platform.findExecutable(
        executablePath,
        extraDirs: _platform.toolInstallDirs,
      ) !=
      null;

  /// Finds the agent as installed (`.cmd`/`.exe` forms on Windows).
  PlatformEnv get _platform => PlatformEnv(environment: environment);

  /// Starts the agent in [workingDirectory], on the user's subscription
  /// login only: never with a paid API key from the Host.
  Future<Process> _start(
    String workingDirectory, [
    List<String> protectedRules = const [],
  ]) async {
    final extra = await setup.prepare();
    final command = ProcessCommand.resolve(
      executablePath,
      setup.arguments(arguments, workingDirectory, protectedRules),
      platform: _platform,
      extraDirs: _platform.toolInstallDirs,
    );
    final process = await Process.start(
      command.executable,
      command.arguments,
      workingDirectory: workingDirectory,
      environment: command.environmentFor({
        ...ProviderEnvironment.forChild(environment),
        ...extra,
      }),
      includeParentEnvironment: false,
      runInShell: false,
    );
    // A write to an agent that already exited fails with "broken pipe" on
    // stdin's done future; unheard, that error escapes and can crash the
    // Host. The exit itself is reported by the caller.
    unawaited(process.stdin.done.catchError((Object _) {}));
    return process;
  }

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) {
    final controller = StreamController<AgentEvent>();
    _processes.begin(request.conversationId);
    _execute(request, controller);
    return controller.stream;
  }

  Future<void> _execute(
    ProviderTurnRequest request,
    StreamController<AgentEvent> controller,
  ) async {
    Process? started;
    try {
      final process = started = await _start(
        request.workingDirectory,
        request.protectedRules ?? const [],
      );
      _processes.attach(request.conversationId, process);
      if (_processes.wasCancelled(request.conversationId)) {
        throw StateError('Stopped before the agent started');
      }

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

      // Output belongs to this turn only once its prompt is sent. Before
      // that, `session/load` replays the whole earlier session as
      // `session/update`s (during the call or just after it returns); passed
      // on, old replies are appended under the new question and saved again.
      var promptSent = false;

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
                  final (:toolName, description: detail) =
                      AcpPermissionInput.fromToolCall(toolCall);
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
                  final chosenOptionId = AcpPermissionAnswer.optionId(
                    (params['options'] as List?) ?? const [],
                    approved: approved,
                  );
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

              if (promptSent) {
                final event = parseAcpNotification(request.conversationId, msg);
                if (event != null && !controller.isClosed) {
                  controller.add(event);
                }
              }
            } catch (_) {}
          });

      await callRpc('initialize', {
        'protocolVersion': 1,
        // Required by the spec (the Gemini CLI refuses to start without it).
        // CodeFusion does not serve files or terminals to the agent.
        'clientCapabilities': {
          'fs': {'readTextFile': false, 'writeTextFile': false},
          'terminal': false,
        },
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

        promptSent = true;
        await callRpc('session/prompt', {
          'sessionId': sessionId,
          'prompt': [
            // ACP has no system-prompt field; attach context once per
            // session so resumed turns don't repeat it in history.
            {
              'type': 'text',
              // A slash command must start the text, or the agent reads it
              // as an ordinary message.
              'text': resumed || SlashCommand.nameOf(request.prompt) != null
                  ? request.prompt
                  : request.promptWithContext,
            },
          ],
        });
      }

      if (!controller.isClosed) {
        controller.add(
          AgentEvent(
            conversationId: request.conversationId,
            kind: _processes.wasCancelled(request.conversationId)
                ? AgentEventKind.cancelled
                : AgentEventKind.completed,
          ),
        );
        await controller.close();
      }
    } catch (e) {
      if (!controller.isClosed) {
        // Stop kills the agent, which fails its pending request: that is
        // the user's choice, not an error.
        final cancelled = _processes.wasCancelled(request.conversationId);
        controller.add(
          AgentEvent(
            conversationId: request.conversationId,
            kind: cancelled ? AgentEventKind.cancelled : AgentEventKind.failed,
            errorMessage: cancelled
                ? null
                : setup.explain(e.toString()) ??
                      describeFailure(e, executablePath, environment),
          ),
        );
        await controller.close();
      }
    } finally {
      final process = started;
      if (process != null) {
        ProcessStopper.stop(process);
        _processes.detach(request.conversationId, process);
      }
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
        } catch (e) {
          // OpenCode runs local models for Auto. Carrying on would silently
          // use its default model, which may be a paid cloud one.
          if (kind == ProviderKind.openCode) {
            throw StateError(
              'OpenCode did not accept the model "${request.model}", so the '
              'turn was not run. Check it appears in `opencode models`. ($e)',
            );
          }
        }
      }
    }
    if (request.effort != null) {
      try {
        await callRpc('session/set_config_option', {
          'sessionId': sessionId,
          'configId': setup.effortConfigId,
          'value': request.effort!,
        });
      } catch (_) {}
    }
    // Same as Claude Code's `acceptEdits`: file edits inside the project run
    // without a prompt; commands and edits elsewhere still come to
    // CodeFusion. Antigravity starts in "default", which asks for every edit.
    if (kind == ProviderKind.antigravity) {
      try {
        await callRpc('session/set_config_option', {
          'sessionId': sessionId,
          'configId': 'mode',
          'value': 'accept-edits',
        });
      } catch (_) {}
    }
  }

  /// Turns known agent errors into something the user can act on.
  static String describeFailure(
    Object error, [
    String? executable,
    Map<String, String>? environment,
  ]) {
    if (executable != null) {
      final start = ProviderEnvironment.startFailure(
        error,
        executable,
        environment,
      );
      if (start != error.toString()) return start;
    }
    final text = error.toString();
    if (text.contains('compaction.failed') ||
        text.contains('cannot be reduced further')) {
      return "The model's context window is too small for the agent's "
          'instructions and tools, so the turn never reached it. For a local '
          'model, load it with a context length of at least 32768 (in LM '
          'Studio: the model\'s load settings, or `lms load <model> '
          '--context-length 32768`).';
    }
    return text;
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
    } else if (kind == 'usage_update') {
      // Tokens in the context and its size (seen live from `agy acp`).
      final used = update?['used'];
      final size = update?['size'];
      if (used is int) {
        return AgentEvent(
          conversationId: conversationId,
          kind: AgentEventKind.usage,
          usage: UsageSnapshot(
            contextTokens: used,
            contextWindow: size is int && size > 0 ? size : null,
          ).toJson(),
        );
      }
    } else if (kind == 'tool_call' && update != null) {
      // Named the way Claude names tools (`Bash`, `Edit` + file_path...), so
      // the chat shows the command and Review Changes sees edited files.
      final (:toolName, description: input) = AcpPermissionInput.fromToolCall(
        update,
      );
      return AgentEvent(
        conversationId: conversationId,
        kind: AgentEventKind.toolCall,
        toolName: toolName,
        toolInput: input,
      );
    } else if (kind == 'tool_call_update' &&
        update != null &&
        update['status'] == 'failed') {
      // A denied or failed tool. Without this the turn just ends silently.
      final (:toolName, description: input) = AcpPermissionInput.fromToolCall(
        update,
      );
      return AgentEvent(
        conversationId: conversationId,
        kind: AgentEventKind.toolError,
        toolName: toolName,
        toolInput: input,
        errorMessage: failureText(update),
      );
    }
    return null;
  }

  /// The first line of a failed tool's output. A user denial is reworded so
  /// the Host shows it as "Permission denied".
  static String failureText(Map<String, Object?> update) {
    var text = '';
    final raw = update['rawOutput'];
    if (raw is String) {
      text = raw;
    } else if (raw is Map && raw['output'] is String) {
      text = raw['output'] as String;
    } else if (update['content'] is List) {
      for (final c in update['content'] as List) {
        final inner = c is Map ? c['content'] : null;
        if (inner is Map && inner['text'] is String) {
          text = inner['text'] as String;
          break;
        }
      }
    }
    final first = text.trim().split('\n').first.trim();
    // Grok: "User rejected the execution", or "Denied by permission policy"
    // for a protected file.
    if (RegExp(
      'denied permission|user rejected|denied by permission policy',
      caseSensitive: false,
    ).hasMatch(first)) {
      return 'Permission denied in CodeFusion: $first';
    }
    return first.isEmpty ? 'Tool failed' : first;
  }

  /// Opens a session in [workingDirectory] and reads the agent's
  /// `available_commands_update`, sent unprompted after `session/new`. No
  /// prompt is sent, so no model turn is run.
  @override
  Future<List<SlashCommand>> listCommands(
    String workingDirectory, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final process = await _start(workingDirectory);
    unawaited(process.stderr.drain<void>().catchError((Object _) {}));
    final found = Completer<List<SlashCommand>>();
    void send(int id, String method, Map<String, Object?> params) {
      try {
        process.stdin.writeln(
          jsonEncode({
            'jsonrpc': '2.0',
            'id': id,
            'method': method,
            'params': params,
          }),
        );
      } catch (_) {}
    }

    final lines = process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            final trimmed = line.trim();
            if (!trimmed.startsWith('{') || found.isCompleted) return;
            try {
              final msg = (jsonDecode(trimmed) as Map).cast<String, Object?>();
              if (msg['id'] == 1) {
                send(2, 'session/new', {
                  'cwd': workingDirectory,
                  'mcpServers': const <Object?>[],
                });
                return;
              }
              final commands = parseAvailableCommands(msg);
              if (commands != null) {
                found.complete([
                  for (final c in commands)
                    if (!setup.hiddenCommands.contains(c.name)) c,
                ]);
              }
            } catch (_) {}
          },
          onDone: () {
            if (!found.isCompleted) found.complete(const []);
          },
        );
    try {
      send(1, 'initialize', {
        'protocolVersion': 1,
        'clientCapabilities': {
          'fs': {'readTextFile': false, 'writeTextFile': false},
          'terminal': false,
        },
        'clientInfo': {'name': 'codefusion', 'version': '0.1.0'},
      });
      return await found.future.timeout(timeout, onTimeout: () => const []);
    } finally {
      await lines.cancel();
      ProcessStopper.stop(process);
    }
  }

  /// The commands in an ACP `available_commands_update` notification, or
  /// `null` when [msg] is something else.
  static List<SlashCommand>? parseAvailableCommands(Map<String, Object?> msg) {
    if (msg['method'] != 'session/update') return null;
    final params = (msg['params'] as Map?)?.cast<String, Object?>();
    final update = (params?['update'] as Map?)?.cast<String, Object?>();
    if (update?['sessionUpdate'] != 'available_commands_update') return null;
    final raw = (update?['availableCommands'] as List?) ?? const [];
    return [
      for (final item in raw)
        if (item is Map && item['name'] is String && item['name'] != '')
          SlashCommand(
            name: item['name'] as String,
            description: (item['description'] as String? ?? '').trim(),
            argumentHint: switch (item['input']) {
              {'hint': final String hint} => hint.trim(),
              _ => '',
            },
          ),
    ];
  }

  @override
  Future<void> cancel(String conversationId) async {
    final proc = _processes.processFor(conversationId);
    final sessionId = _activeSessions[conversationId];
    if (proc != null && sessionId != null) {
      try {
        proc.stdin.writeln(
          jsonEncode({
            'jsonrpc': '2.0',
            'method': 'session/cancel',
            'params': {'sessionId': sessionId},
          }),
        );
      } catch (_) {}
    }
    _processes.cancel(conversationId);
  }
}
