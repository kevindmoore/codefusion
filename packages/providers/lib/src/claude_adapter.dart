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

  static List<String> buildArgs(ProviderTurnRequest request) {
    final interactive = request.onPermissionRequest != null;
    final effort = request.validatedEffort;
    return <String>[
      '-p',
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
              'message': 'User denied permission in CodeFusion.',
            },
    },
  };

  Future<void> _execute(
    ProviderTurnRequest request,
    StreamController<AgentEvent> controller,
  ) async {
    try {
      final interactive = request.onPermissionRequest != null;
      final args = buildArgs(request);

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

      process.stdout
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
              final task = _handleControlRequest(
                decoded,
                request,
                process,
                controller,
                () => stdinClosed,
              );
              pendingControls.add(task);
              return;
            }

            for (final event in parseStreamJsonMap(
              request.conversationId,
              decoded,
            )) {
              if (!controller.isClosed) {
                controller.add(event);
              }
            }

            if (interactive && type == 'result') {
              unawaited(closeStdin());
            }
          });

      final stderrBuf = StringBuffer();
      process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(stderrBuf.writeln);

      final code = await process.exitCode;
      await closeStdin();
      if (pendingControls.isNotEmpty) {
        await Future.wait(pendingControls).catchError((_) => const <void>[]);
      }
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
    Map<String, Object?> json,
  ) {
    final events = <AgentEvent>[];
    final type = json['type'] as String?;
    final subtype = json['subtype'] as String?;

    if (type == 'system' && subtype == 'init') {
      final sessionId = json['session_id'] as String?;
      if (sessionId != null) {
        events.add(
          AgentEvent(
            conversationId: conversationId,
            kind: AgentEventKind.sessionBound,
            nativeSessionId: sessionId,
          ),
        );
      }
      return events;
    }

    if (type == 'assistant') {
      final message = (json['message'] as Map?)?.cast<String, Object?>();
      final content = (message?['content'] as List?) ?? const [];
      for (final item in content) {
        if (item is Map) {
          final itemType = item['type'] as String?;
          if (itemType == 'text') {
            events.add(
              AgentEvent(
                conversationId: conversationId,
                kind: AgentEventKind.textDelta,
                text: item['text'] as String? ?? '',
              ),
            );
          } else if (itemType == 'tool_use') {
            events.add(
              AgentEvent(
                conversationId: conversationId,
                kind: AgentEventKind.toolCall,
                toolName: item['name'] as String? ?? 'tool',
                toolInput: jsonEncode(item['input'] ?? const {}),
              ),
            );
          }
        }
      }
      return events;
    }

    if (type == 'user') {
      final message = (json['message'] as Map?)?.cast<String, Object?>();
      final content = (message?['content'] as List?) ?? const [];
      for (final item in content) {
        if (item is Map &&
            item['type'] == 'tool_result' &&
            item['is_error'] == true) {
          final errMsg = _extractToolResultText(item['content']);
          if (errMsg.isNotEmpty) {
            events.add(
              AgentEvent(
                conversationId: conversationId,
                kind: AgentEventKind.toolError,
                toolName: item['tool_use_id'] as String?,
                errorMessage: errMsg,
              ),
            );
          }
        }
      }
      return events;
    }

    if (type == 'result') {
      final denials = json['permission_denials'];
      if (denials is List) {
        for (final denial in denials) {
          if (denial is Map) {
            final toolName = denial['tool_name'] as String? ?? 'Tool';
            final input = denial['tool_input'];
            final inputStr = input != null ? jsonEncode(input) : null;
            events.add(
              AgentEvent(
                conversationId: conversationId,
                kind: AgentEventKind.toolError,
                toolName: toolName,
                toolInput: inputStr,
                errorMessage: 'Permission denied for $toolName',
              ),
            );
          }
        }
      }
      if (json['is_error'] == true) {
        final resultText = json['result'] as String?;
        final errors = json['errors'];
        final errMsg = (resultText != null && resultText.trim().isNotEmpty)
            ? resultText.trim()
            : (errors is List && errors.isNotEmpty
                  ? errors.join('\n')
                  : 'Claude reported an error');
        events.add(
          AgentEvent(
            conversationId: conversationId,
            kind: AgentEventKind.toolError,
            errorMessage: errMsg,
          ),
        );
      }
    }

    return events;
  }

  static String _extractToolResultText(Object? content) {
    if (content is String) return content.trim();
    if (content is List) {
      final parts = <String>[];
      for (final part in content) {
        if (part is Map && part['type'] == 'text') {
          final text = part['text'] as String?;
          if (text != null && text.trim().isNotEmpty) {
            parts.add(text.trim());
          }
        }
      }
      return parts.join('\n');
    }
    return '';
  }

  @override
  Future<void> cancel(String conversationId) async {
    final proc = _running.remove(conversationId);
    proc?.kill(ProcessSignal.sigterm);
  }
}
