import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:core/io.dart';
import 'package:providers/src/claude_input_lifetime.dart';
import 'package:providers/src/claude_settings_composer.dart';
import 'package:providers/src/claude_stream_parser.dart';
import 'package:providers/src/provider_adapter.dart';
import 'package:providers/src/provider_environment.dart';
import 'package:providers/src/turn_process_registry.dart';

class ClaudeCodeAdapter implements AiProviderAdapter, SlashCommandSource {
  /// [environment] replaces the Host's environment as the base the child's
  /// is built from (tests); paid API keys are removed either way.
  ClaudeCodeAdapter({
    this._executablePath,
    this.environment,
    this.inputIdleTimeout = const Duration(seconds: 60),
  });

  final String? _executablePath;

  /// The given path, else looked up on every use, so a Claude Code
  /// installed while the Host runs is found without a restart.
  String get executablePath => _executablePath ?? _resolveDefaultExecutable();
  final Map<String, String>? environment;

  /// See [ClaudeInputLifetime.idleTimeout].
  final Duration inputIdleTimeout;
  final _processes = TurnProcessRegistry();

  /// The native installer's copy (`~/.local/bin/claude`, `claude.exe` on
  /// Windows) when it exists, else `claude` from `PATH`.
  String _resolveDefaultExecutable() {
    final env = _platform;
    return env.findExecutable(env.inHome(['.local', 'bin', 'claude'])) ??
        env.findExecutable('claude', extraDirs: env.toolInstallDirs) ??
        'claude';
  }

  PlatformEnv get _platform => PlatformEnv(environment: environment);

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
  Future<bool> isAvailable() async =>
      _platform.findExecutable(executablePath) != null;

  @override
  Stream<AgentEvent> runTurn(ProviderTurnRequest request) {
    final controller = StreamController<AgentEvent>();
    _processes.begin(request.conversationId);
    _execute(request, controller);
    return controller.stream;
  }

  /// Commands Claude may run without asking. Each is read-only or a
  /// verification step. Broad prefixes such as `git *` or `dart *` are
  /// deliberately absent: `git -c alias.x='!sh …'` and `dart run` execute
  /// arbitrary code. Anything else goes to the user as a permission prompt
  /// (interactive mode) or is denied (print mode).
  static const allowedTools = <String>[
    'Read',
    'Edit',
    'Write',
    'Glob',
    'Grep',
    'Bash(flutter analyze)',
    'Bash(flutter analyze *)',
    'Bash(flutter test)',
    'Bash(flutter test *)',
    'Bash(flutter pub get)',
    'Bash(dart analyze)',
    'Bash(dart analyze *)',
    'Bash(dart test)',
    'Bash(dart test *)',
    'Bash(dart format *)',
    'Bash(dart pub get)',
    'Bash(git status)',
    'Bash(git status *)',
    'Bash(git diff)',
    'Bash(git diff *)',
    'Bash(git log)',
    'Bash(git log *)',
    'Bash(git show *)',
  ];

  /// Overrides [allowedTools]: flags that let read-only git commands write
  /// files or launch external programs.
  static const disallowedTools = <String>[
    'Bash(git *--output*)',
    'Bash(git *--ext-diff*)',
    'Bash(git *-c *)',
  ];

  /// [settingsPath] is a [ClaudeSettingsComposer] document that replaces the
  /// user, project and local settings files for this turn.
  static List<String> buildArgs(
    ProviderTurnRequest request, {
    String? settingsPath,
  }) {
    final interactive = request.onPermissionRequest != null;
    final effort = request.validatedEffort;
    return <String>[
      '-p',
      if (settingsPath != null) ...[
        '--setting-sources',
        '',
        '--settings',
        settingsPath,
      ],
      '--output-format',
      'stream-json',
      if (interactive) ...[
        '--input-format',
        'stream-json',
        '--permission-prompt-tool',
        'stdio',
      ],
      '--verbose',
      '--permission-mode',
      'acceptEdits',
      '--allowedTools',
      allowedTools.join(','),
      '--disallowedTools',
      disallowedTools.join(','),
      if (request.nativeSessionId != null) ...[
        '--resume',
        request.nativeSessionId!,
      ],
      if (request.model != null) ...['--model', request.model!],
      if (effort != null) ...['--effort', effort],
      if (request.systemPromptAppend != null) ...[
        '--append-system-prompt',
        request.systemPromptAppend!,
      ],
      // `--` stops option parsing, so a prompt that starts with `-` is
      // always read as the prompt and never as a CLI flag.
      if (!interactive) ...['--', request.prompt],
    ];
  }

  static Map<String, Object?> buildUserPromptMessage(String prompt) => {
    'type': 'user',
    'message': {'role': 'user', 'content': prompt},
  };

  static Map<String, Object?> buildControlResponse({
    required String requestId,
    required bool approved,
    Map<String, Object?>? updatedInput,
  }) => {
    'type': 'control_response',
    'response': {
      'subtype': 'success',
      'request_id': requestId,
      'response': approved
          ? {'behavior': 'allow', 'updatedInput': updatedInput ?? const {}}
          : {
              'behavior': 'deny',
              'message':
                  'Denied in CodeFusion, by the user or by a saved '
                  '"Always Deny" rule (Settings > Tool permissions). '
                  'Do not retry the same command.',
            },
    },
  };

  Future<void> _execute(
    ProviderTurnRequest request,
    StreamController<AgentEvent> controller,
  ) async {
    File? settingsFile;
    try {
      final interactive = request.onPermissionRequest != null;
      final protectedRules = request.protectedRules;
      if (interactive && protectedRules != null) {
        settingsFile = await ClaudeSettingsComposer.writeTemp(
          ClaudeSettingsComposer.compose(
            ClaudeSettingsComposer.loadMerged(request.workingDirectory),
            protectedRules,
          ),
        );
      }
      final args = buildArgs(request, settingsPath: settingsFile?.path);

      // Preserve subscription OAuth; do not silently switch to paid API keys.
      // The prompt is an argument: started safely even as `claude.cmd`.
      final command = ProcessCommand.resolve(
        executablePath,
        args,
        platform: _platform,
      );
      final process = await Process.start(
        command.executable,
        command.arguments,
        workingDirectory: request.workingDirectory,
        environment: command.environmentFor(
          ProviderEnvironment.forChild(environment),
        ),
        includeParentEnvironment: false,
        runInShell: false,
      );
      // A write after Claude exited fails with "broken pipe" on stdin's
      // done future; unheard, that error escapes and can crash the Host.
      unawaited(process.stdin.done.catchError((Object _) {}));
      _processes.attach(request.conversationId, process);
      if (_processes.wasCancelled(request.conversationId)) {
        await process.exitCode;
        throw StateError('Stopped before Claude started');
      }

      var stdinClosed = false;
      Future<void> closeStdin() async {
        if (stdinClosed) return;
        stdinClosed = true;
        try {
          await process.stdin.close();
        } catch (_) {}
      }

      if (interactive) {
        process.stdin.writeln(
          jsonEncode(buildUserPromptMessage(request.prompt)),
        );
        await process.stdin.flush();
      } else {
        await closeStdin();
      }

      final pendingControls = <Future<void>>[];
      final toolNamesByUseId = <String, String>{};
      final toolInputsByUseId = <String, String>{};
      final lifetime = ClaudeInputLifetime(idleTimeout: inputIdleTimeout);
      Timer? idleTimer;
      void armIdleClose() {
        idleTimer?.cancel();
        if (!interactive || stdinClosed || !lifetime.sawResult) return;
        idleTimer = Timer(lifetime.idleTimeout, () {
          if (lifetime.idleCloseAllowed) unawaited(closeStdin());
        });
      }

      final stdoutDone = process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            final trimmed = line.trim();
            if (!trimmed.startsWith('{')) return;

            Map<String, Object?>? decoded;
            try {
              final raw = jsonDecode(trimmed);
              if (raw is Map) {
                decoded = raw.cast<String, Object?>();
              }
            } catch (_) {
              return;
            }
            if (decoded == null) return;

            final type = decoded['type'] as String?;
            if (interactive && type == 'control_request') {
              lifetime.promptOpened();
              final task =
                  _handleControlRequest(
                    decoded,
                    request,
                    process,
                    controller,
                    () => stdinClosed,
                  ).whenComplete(() {
                    lifetime.promptClosed();
                    armIdleClose();
                  });
              pendingControls.add(task);
              return;
            }
            if (interactive && lifetime.onMessage(decoded)) {
              // After the events below are forwarded.
              scheduleMicrotask(() => unawaited(closeStdin()));
            }
            armIdleClose();

            for (final event in parseStreamJsonMap(
              request.conversationId,
              decoded,
              toolNamesByUseId: toolNamesByUseId,
              toolInputsByUseId: toolInputsByUseId,
            )) {
              if (!controller.isClosed) {
                controller.add(event);
              }
            }
          })
          .asFuture<void>();

      final stderrBuf = StringBuffer();
      final stderrDone = process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(stderrBuf.writeln)
          .asFuture<void>();

      final code = await process.exitCode;
      idleTimer?.cancel();
      // The last lines (often the `result`) may still be in the pipe.
      // A background child that inherited the pipe can hold it open, so the
      // wait is bounded.
      await Future.wait([stdoutDone, stderrDone])
          .timeout(const Duration(seconds: 5))
          .catchError((_) => const <void>[]);
      await closeStdin();
      // After a Stop, a prompt may never be answered (the user is gone, or
      // the Host denies it late); waiting for it would hang the turn.
      if (pendingControls.isNotEmpty &&
          !_processes.wasCancelled(request.conversationId)) {
        await Future.wait(pendingControls)
            .timeout(const Duration(seconds: 5))
            .catchError((_) => const <void>[]);
      }
      _processes.detach(request.conversationId, process);

      if (!controller.isClosed) {
        if (_processes.wasCancelled(request.conversationId)) {
          // Stopped by the user (exit 143): not a failure.
          controller.add(
            AgentEvent(
              conversationId: request.conversationId,
              kind: AgentEventKind.cancelled,
            ),
          );
        } else if (code == 0) {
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
    } finally {
      await settingsFile?.parent.delete(recursive: true).catchError((_) {
        return settingsFile!.parent;
      });
    }
  }

  Future<void> _handleControlRequest(
    Map<String, Object?> msg,
    ProviderTurnRequest request,
    Process process,
    StreamController<AgentEvent> controller,
    bool Function() isStdinClosed,
  ) async {
    final reqId = msg['request_id'] as String?;
    final body = (msg['request'] as Map?)?.cast<String, Object?>();
    if (reqId == null || body == null) return;
    if (body['subtype'] != 'can_use_tool') return;

    final toolName = (body['tool_name'] as String?) ?? 'Tool';
    final rawInput = (body['input'] as Map?)?.cast<String, Object?>();
    final detail = rawInput != null ? jsonEncode(rawInput) : toolName;

    final onQuestion = request.onQuestion;
    if (toolName == askUserQuestionTool &&
        rawInput != null &&
        onQuestion != null) {
      await _handleQuestion(
        reqId,
        rawInput,
        detail,
        request,
        process,
        controller,
        isStdinClosed,
      );
      return;
    }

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
        await (request.onPermissionRequest?.call(reqId, toolName, detail) ??
            Future.value(false));

    if (isStdinClosed()) return;
    try {
      process.stdin.writeln(
        jsonEncode(
          buildControlResponse(
            requestId: reqId,
            approved: approved,
            updatedInput: rawInput,
          ),
        ),
      );
      await process.stdin.flush();
    } catch (_) {}
  }

  /// Claude's tool for putting questions to the user. Its answers go back
  /// in the `answers` field of the allowed input.
  static const askUserQuestionTool = 'AskUserQuestion';

  /// The allow reply to an `AskUserQuestion` request: the tool's own input
  /// plus [answers] (question text to the chosen answer), or a denial when
  /// the user gave none.
  static Map<String, Object?> buildQuestionResponse({
    required String requestId,
    required Map<String, Object?> input,
    required Map<String, String>? answers,
  }) => buildControlResponse(
    requestId: requestId,
    approved: answers != null && answers.isNotEmpty,
    updatedInput: {...input, 'answers': answers ?? const <String, String>{}},
  );

  Future<void> _handleQuestion(
    String reqId,
    Map<String, Object?> rawInput,
    String detail,
    ProviderTurnRequest request,
    Process process,
    StreamController<AgentEvent> controller,
    bool Function() isStdinClosed,
  ) async {
    if (!controller.isClosed) {
      controller.add(
        AgentEvent(
          conversationId: request.conversationId,
          kind: AgentEventKind.permissionRequest,
          requestId: reqId,
          toolName: askUserQuestionTool,
          toolInput: detail,
        ),
      );
    }
    final answers = await request.onQuestion!(reqId, rawInput);
    if (isStdinClosed()) return;
    try {
      process.stdin.writeln(
        jsonEncode(
          buildQuestionResponse(
            requestId: reqId,
            input: rawInput,
            answers: answers,
          ),
        ),
      );
      await process.stdin.flush();
    } catch (_) {}
  }

  static AgentEvent? parseStreamJsonLine(String conversationId, String line) {
    final events = parseStreamJsonEvents(conversationId, line);
    return events.isEmpty ? null : events.first;
  }

  static List<AgentEvent> parseStreamJsonEvents(
    String conversationId,
    String line,
  ) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('{')) return const [];
    try {
      final raw = jsonDecode(trimmed);
      if (raw is! Map) return const [];
      return parseStreamJsonMap(conversationId, raw.cast<String, Object?>());
    } catch (_) {
      return const [];
    }
  }

  static List<AgentEvent> parseStreamJsonMap(
    String conversationId,
    Map<String, Object?> json, {
    Map<String, String>? toolNamesByUseId,
    Map<String, String>? toolInputsByUseId,
  }) => ClaudeStreamParser.parseMap(
    conversationId,
    json,
    toolNamesByUseId: toolNamesByUseId,
    toolInputsByUseId: toolInputsByUseId,
  );

  @override
  Future<void> cancel(String conversationId) async =>
      _processes.cancel(conversationId);

  /// Asks Claude Code for its commands with the SDK's `initialize` control
  /// request, which answers before any prompt, so no model turn is run.
  /// Settings files are off (as for an interactive turn), so the user's
  /// SessionStart hooks don't fire for a lookup.
  @override
  Future<List<SlashCommand>> listCommands(
    String workingDirectory, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final command = ProcessCommand.resolve(executablePath, const [
      '-p',
      '--setting-sources',
      '',
      '--output-format',
      'stream-json',
      '--input-format',
      'stream-json',
      '--verbose',
    ], platform: _platform);
    final process = await Process.start(
      command.executable,
      command.arguments,
      workingDirectory: workingDirectory,
      environment: command.environmentFor(
        ProviderEnvironment.forChild(environment),
      ),
      includeParentEnvironment: false,
      runInShell: false,
    );
    unawaited(process.stdin.done.catchError((Object _) {}));
    unawaited(process.stderr.drain<void>().catchError((Object _) {}));
    try {
      process.stdin.writeln(
        jsonEncode({
          'type': 'control_request',
          'request_id': _commandsRequestId,
          'request': {'subtype': 'initialize'},
        }),
      );
      await process.stdin.flush();
      final reply = await process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .map(_decodeObject)
          .firstWhere(
            (m) =>
                m != null &&
                m['type'] == 'control_response' &&
                (m['response'] as Map?)?['request_id'] == _commandsRequestId,
            orElse: () => null,
          )
          .timeout(timeout);
      final response = ((reply?['response'] as Map?)?['response'] as Map?)
          ?.cast<String, Object?>();
      return response == null ? const [] : parseCommands(response);
    } finally {
      ProcessStopper.stop(process);
    }
  }

  static const _commandsRequestId = 'codefusion-commands';

  static Map<String, Object?>? _decodeObject(String line) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('{')) return null;
    try {
      final raw = jsonDecode(trimmed);
      return raw is Map ? raw.cast<String, Object?>() : null;
    } catch (_) {
      return null;
    }
  }

  /// Commands that only change Claude Code's own terminal screen, which
  /// CodeFusion doesn't show.
  static const terminalOnlyCommands = {
    'color',
    'focus',
    'heapdump',
    'doctor',
    'reload-plugins',
  };

  /// The commands in an `initialize` [response], minus internal, removed and
  /// terminal-only ones. The short menu description is preferred.
  static List<SlashCommand> parseCommands(Map<String, Object?> response) {
    final raw = (response['commands'] as List?) ?? const [];
    final commands = <SlashCommand>[];
    final seen = <String>{};
    for (final item in raw) {
      if (item is! Map) continue;
      final name = item['name'];
      if (name is! String || name.isEmpty || name.startsWith('_')) continue;
      if (terminalOnlyCommands.contains(name) || !seen.add(name)) continue;
      final menu = item['menuDescription'];
      final full = item['description'];
      final description = (menu is String && menu.trim().isNotEmpty)
          ? menu.trim()
          : (full is String ? full.trim() : '');
      if (description.startsWith('(removed)') ||
          description.startsWith('Renamed to')) {
        continue;
      }
      final hint = item['argumentHint'];
      commands.add(
        SlashCommand(
          name: name,
          description: description,
          argumentHint: hint is String ? hint.trim() : '',
        ),
      );
    }
    return commands;
  }
}
