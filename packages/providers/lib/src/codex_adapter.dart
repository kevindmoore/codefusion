import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:core/io.dart';
import 'package:providers/src/codex_context_window.dart';
import 'package:providers/src/provider_adapter.dart';
import 'package:providers/src/provider_environment.dart';
import 'package:providers/src/turn_process_registry.dart';

class CodexAdapter implements AiProviderAdapter {
  /// [environment] replaces the Host's environment as the base the child's
  /// is built from (tests); paid API keys are removed either way.
  CodexAdapter({this.executablePath = 'codex', this.environment});

  final String executablePath;
  final Map<String, String>? environment;
  final _processes = TurnProcessRegistry();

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
  Future<bool> isAvailable() async =>
      _platform.findExecutable(
        executablePath,
        extraDirs: _platform.toolInstallDirs,
      ) !=
      null;

  /// Finds `codex` as installed (`codex.cmd` from npm on Windows).
  PlatformEnv get _platform => PlatformEnv(environment: environment);

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) {
    final controller = StreamController<AgentEvent>();
    _processes.begin(request.conversationId);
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

      // The prompt is an argument: started safely even as `codex.cmd`.
      final command = ProcessCommand.resolve(
        executablePath,
        args,
        platform: _platform,
        extraDirs: _platform.toolInstallDirs,
      );
      final process = await Process.start(
        command.executable,
        command.arguments,
        workingDirectory: request.workingDirectory,
        // Subscription login only: never a paid API key from the Host.
        environment: command.environmentFor(
          ProviderEnvironment.forChild(environment),
        ),
        includeParentEnvironment: false,
        runInShell: false,
      );
      _processes.attach(request.conversationId, process);
      await process.stdin.close();

      final stderrBuf = StringBuffer();
      final stderrDone = process.stderr
          .transform(utf8.decoder)
          .listen(stderrBuf.write)
          .asFuture<void>();

      final stdoutDone = process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            final event = parseCodexJsonLine(
              request.conversationId,
              line,
              model: request.model,
            );
            if (event != null && !controller.isClosed) {
              controller.add(event);
            }
          })
          .asFuture<void>();

      final code = await process.exitCode;
      // The final lines (the reply, usage) may still be in the pipe; a
      // background child holding it open must not stall the turn.
      await Future.wait([stdoutDone, stderrDone])
          .timeout(const Duration(seconds: 5))
          .catchError((_) => const <void>[]);
      _processes.detach(request.conversationId, process);
      if (!controller.isClosed) {
        final errText = stderrBuf.toString().trim();
        final cancelled = _processes.wasCancelled(request.conversationId);
        controller.add(
          AgentEvent(
            conversationId: request.conversationId,
            kind: cancelled
                ? AgentEventKind.cancelled
                : code == 0
                ? AgentEventKind.completed
                : AgentEventKind.failed,
            errorMessage: code == 0 || cancelled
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
        final cancelled = _processes.wasCancelled(request.conversationId);
        controller.add(
          AgentEvent(
            conversationId: request.conversationId,
            kind: cancelled ? AgentEventKind.cancelled : AgentEventKind.failed,
            errorMessage: cancelled
                ? null
                : ProviderEnvironment.startFailure(
                    e,
                    executablePath,
                    environment,
                  ),
          ),
        );
        await controller.close();
      }
    }
  }

  /// [model] is the model the turn asked for, used to find its context window
  /// when the turn ends. [contextWindow] overrides that lookup (for tests).
  static AgentEvent? parseCodexJsonLine(
    String conversationId,
    String line, {
    String? model,
    int? Function(String? model) contextWindow = CodexContextWindow.lookup,
  }) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('{')) return null;
    try {
      final json = (jsonDecode(trimmed) as Map).cast<String, Object?>();
      final type = json['type'] as String?;
      if (type == 'turn.completed') {
        // `codex exec` starts a fresh session each turn, so this turn's
        // prompt size is how full the context is.
        final usage = (json['usage'] as Map?)?.cast<String, Object?>();
        final input = usage?['input_tokens'];
        if (input is! int) return null;
        final output = usage?['output_tokens'];
        return AgentEvent(
          conversationId: conversationId,
          kind: AgentEventKind.usage,
          usage: UsageSnapshot(
            contextTokens: input + (output is int ? output : 0),
            contextWindow: contextWindow(model),
            model: model,
          ).toJson(),
        );
      }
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
  Future<void> cancel(String conversationId) async =>
      _processes.cancel(conversationId);
}
