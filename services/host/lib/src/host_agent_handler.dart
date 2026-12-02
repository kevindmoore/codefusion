import 'dart:async';
import 'dart:io';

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
  });

  final CodeFusionDatabase db;
  final ProviderRegistry providerRegistry;
  final PermissionBroker permissionBroker;
  final void Function(String method, Map<String, Object?> payload) emitEvent;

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
      try {
        await for (final event in adapter.runTurn(
          ProviderTurnRequest(
            conversationId: convId,
            workingDirectory: workingDir,
            prompt: text,
            nativeSessionId: payload['nativeSessionId'] as String?,
            model: payload['model'] as String?,
            effort: payload['effort'] as String?,
            onPermissionRequest: (reqId, toolName, desc) {
              emitEvent(HostMethods.eventPermissionRequested, {
                'requestId': reqId,
                'conversationId': convId,
                'toolName': toolName,
                'description': desc,
              });
              return permissionBroker.requestApproval(reqId);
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
            emitEvent(HostMethods.eventAgentDelta, {
              'conversationId': convId,
              'role': 'assistant',
              'status': ConversationStatus.completed.name,
              'text': '',
              'done': true,
            });
          } else if (event.kind == AgentEventKind.failed) {
            final errText = 'Error: ${event.errorMessage ?? 'unknown'}';
            await db.appendMessage(
              ConversationMessage(
                id: 'err-${DateTime.now().microsecondsSinceEpoch}',
                conversationId: convId,
                role: 'assistant',
                text: errText,
                createdAt: DateTime.now().toUtc(),
              ),
            );
            await db.updateConversationSession(
              convId,
              status: ConversationStatus.failed,
            );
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
        await db.updateConversationSession(
          convId,
          status: ConversationStatus.failed,
        );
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
