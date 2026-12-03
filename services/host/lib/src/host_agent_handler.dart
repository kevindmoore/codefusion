import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/git_engine.dart';
import 'package:codefusion_host/src/permission_broker.dart';
import 'package:core/core.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';

class HostAgentHandler {
  HostAgentHandler({
    required this.db,
    required this.providerRegistry,
    required this.permissionBroker,
    required this.emitEvent,
    this.gitEngine,
    this.buildTurnContext,
  });

  final CodeFusionDatabase db;
  final ProviderRegistry providerRegistry;
  final PermissionBroker permissionBroker;
  final void Function(String method, Map<String, Object?> payload) emitEvent;
  final GitEngine? gitEngine;

  /// Supplies LifeOS + memory context for a turn; `null` result means none.
  final Future<String?> Function({
    required String conversationId,
    required ProviderKind provider,
    required String workingDirectory,
    required String prompt,
  })?
  buildTurnContext;

  Future<Map<String, Object?>> sendConversationMessage(
    Map<String, Object?> payload,
  ) async {
    final convId = payload['conversationId'] as String;
    final text = payload['text'] as String;
    final execute = payload['executeProvider'] == true;
    final now = DateTime.now().toUtc();

    await db.appendMessage(
      ConversationMessage(
        id: 'user-${now.microsecondsSinceEpoch}',
        conversationId: convId,
        role: 'user',
        text: text,
        createdAt: now,
      ),
    );

    if (!execute) {
      final reply = 'Received instruction: $text';
      await db.appendMessage(
        ConversationMessage(
          id: 'asst-${DateTime.now().microsecondsSinceEpoch}',
          conversationId: convId,
          role: 'assistant',
          text: reply,
          createdAt: DateTime.now().toUtc(),
        ),
      );
      emitEvent(HostMethods.eventAgentDelta, {
        'conversationId': convId,
        'role': 'assistant',
        'text': reply,
        'done': true,
      });
      return {'accepted': true};
    }

    final providerName =
        (payload['provider'] as String?) ?? ProviderKind.claudeCode.name;
    final kind = ProviderKind.values.byName(providerName);
    final workingDir =
        (payload['workingDirectory'] as String?) ?? Directory.current.path;
    final adapter = providerRegistry.get(kind);
    if (adapter == null) {
      throw StateError('No adapter registered for ${kind.name}');
    }

    final turnContext = await buildTurnContext?.call(
      conversationId: convId,
      provider: kind,
      workingDirectory: workingDir,
      prompt: text,
    );

    await db.updateConversationSession(
      convId,
      status: ConversationStatus.working,
    );
    emitEvent(HostMethods.eventAgentDelta, {
      'conversationId': convId,
      'status': ConversationStatus.working.name,
      'done': false,
    });

    unawaited(() async {
      final assistantBuf = StringBuffer();
      GitBaseline? turnBaseline;
      var beforeMap = <String, String>{};
      if (gitEngine != null) {
        try {
          turnBaseline = await gitEngine!.captureBaseline(
            assignmentId: 'turn-$convId',
            repositoryDir: workingDir,
            executionDir: workingDir,
          );
          final beforeFiles = await gitEngine!.getChangedFiles(
            workingDir,
            turnBaseline.baseSha,
          );
          beforeMap = {
            for (final f in beforeFiles)
              f.path: '${f.status}:${f.additions}:${f.deletions}',
          };
        } catch (_) {
          turnBaseline = null;
        }
      }
      try {
        await for (final event in adapter.runTurn(
          ProviderTurnRequest(
            conversationId: convId,
            workingDirectory: workingDir,
            prompt: text,
            nativeSessionId: payload['nativeSessionId'] as String?,
            model: payload['model'] as String?,
            effort: payload['effort'] as String?,
            systemPromptAppend: turnContext,
            onPermissionRequest: (reqId, toolName, desc) async {
              await db.updateConversationSession(
                convId,
                status: ConversationStatus.waitingForPermission,
              );
              emitEvent(HostMethods.eventAgentDelta, {
                'conversationId': convId,
                'status': ConversationStatus.waitingForPermission.name,
                'done': false,
              });
              emitEvent(HostMethods.eventPermissionRequested, {
                'requestId': reqId,
                'conversationId': convId,
                'toolName': toolName,
                'description': desc,
              });
              final approved = await permissionBroker.requestApproval(reqId);
              await db.updateConversationSession(
                convId,
                status: ConversationStatus.working,
              );
              emitEvent(HostMethods.eventAgentDelta, {
                'conversationId': convId,
                'status': ConversationStatus.working.name,
                'done': false,
              });
              return approved;
            },
          ),
        )) {
          if (event.kind == AgentEventKind.sessionBound &&
              event.nativeSessionId != null) {
            await db.updateConversationSession(
              convId,
              nativeSessionId: event.nativeSessionId,
            );
            emitEvent(HostMethods.eventAgentDelta, {
              'conversationId': convId,
              'nativeSessionId': event.nativeSessionId,
              'done': false,
            });
          } else if (event.kind == AgentEventKind.toolCall) {
            await db.appendMessage(
              ConversationMessage(
                id: 'tool-${DateTime.now().microsecondsSinceEpoch}',
                conversationId: convId,
                role: 'tool',
                text: 'Used tool: ${event.toolName ?? 'tool'}',
                toolDetails: event.toolInput,
                createdAt: DateTime.now().toUtc(),
              ),
            );
            emitEvent(HostMethods.eventAgentDelta, {
              'conversationId': convId,
              'role': 'tool',
              'toolName': event.toolName,
              'toolInput': event.toolInput,
              'done': false,
            });
          } else if (event.kind == AgentEventKind.toolError) {
            final errNow = DateTime.now().toUtc();
            emitEvent(HostMethods.eventAgentError, {
              'id': 'err-${errNow.microsecondsSinceEpoch}',
              'conversationId': convId,
              'title': event.toolName != null && event.toolName!.isNotEmpty
                  ? 'Tool error: ${event.toolName}'
                  : 'Execution error',
              'message': event.errorMessage ?? 'Tool execution failed',
              if (event.toolName != null) 'toolName': event.toolName,
              if (event.toolInput != null) 'toolInput': event.toolInput,
              'createdAt': errNow.toIso8601String(),
            });
          } else if (event.kind == AgentEventKind.textDelta &&
              event.text != null) {
            assistantBuf.write(event.text);
            emitEvent(HostMethods.eventAgentDelta, {
              'conversationId': convId,
              'role': 'assistant',
              'text': event.text,
              'done': false,
            });
          } else if (event.kind == AgentEventKind.completed) {
            if (assistantBuf.isNotEmpty) {
              await db.appendMessage(
                ConversationMessage(
                  id: 'asst-${DateTime.now().microsecondsSinceEpoch}',
                  conversationId: convId,
                  role: 'assistant',
                  text: assistantBuf.toString(),
                  createdAt: DateTime.now().toUtc(),
                ),
              );
            }
            await db.updateConversationSession(
              convId,
              status: ConversationStatus.completed,
            );
            var turnChanged = const <GitChangedFile>[];
            if (gitEngine != null && turnBaseline != null) {
              try {
                final afterFiles = await gitEngine!.getChangedFiles(
                  workingDir,
                  turnBaseline.baseSha,
                );
                turnChanged = afterFiles
                    .where(
                      (f) =>
                          beforeMap[f.path] !=
                          '${f.status}:${f.additions}:${f.deletions}',
                    )
                    .toList();
              } catch (_) {}
            }
            emitEvent(HostMethods.eventAgentDelta, {
              'conversationId': convId,
              'role': 'assistant',
              'status': ConversationStatus.completed.name,
              'text': '',
              'done': true,
              if (turnChanged.isNotEmpty)
                'turnChangedFiles': [for (final f in turnChanged) f.toJson()],
            });
          } else if (event.kind == AgentEventKind.failed) {
            final errNow = DateTime.now().toUtc();
            final rawErr = event.errorMessage ?? 'unknown';
            final errText = 'Error: $rawErr';
            await db.appendMessage(
              ConversationMessage(
                id: 'err-${errNow.microsecondsSinceEpoch}',
                conversationId: convId,
                role: 'assistant',
                text: errText,
                createdAt: errNow,
              ),
            );
            await db.updateConversationSession(
              convId,
              status: ConversationStatus.failed,
            );
            emitEvent(HostMethods.eventAgentError, {
              'id': 'err-${errNow.microsecondsSinceEpoch}',
              'conversationId': convId,
              'title': 'Agent turn failed',
              'message': rawErr,
              'createdAt': errNow.toIso8601String(),
            });
            emitEvent(HostMethods.eventAgentDelta, {
              'conversationId': convId,
              'role': 'assistant',
              'status': ConversationStatus.failed.name,
              'text': errText,
              'done': true,
            });
          }
        }
      } catch (e) {
        final errNow = DateTime.now().toUtc();
        await db.updateConversationSession(
          convId,
          status: ConversationStatus.failed,
        );
        emitEvent(HostMethods.eventAgentError, {
          'id': 'err-${errNow.microsecondsSinceEpoch}',
          'conversationId': convId,
          'title': 'Agent error',
          'message': e.toString(),
          'createdAt': errNow.toIso8601String(),
        });
        emitEvent(HostMethods.eventAgentDelta, {
          'conversationId': convId,
          'role': 'assistant',
          'status': ConversationStatus.failed.name,
          'text': 'Error: $e',
          'done': true,
        });
      }
    }());
    return {'accepted': true, 'streaming': true};
  }
}
