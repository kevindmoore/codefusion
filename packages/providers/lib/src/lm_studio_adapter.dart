import 'dart:async';

import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:providers/src/provider_adapter.dart';

class LmStudioAdapter implements AiProviderAdapter {
  LmStudioAdapter({this.baseUrl = 'http://127.0.0.1:1234', Dio? dio})
    : _dio = dio ?? Dio();

  final String baseUrl;
  final Dio _dio;
  final Map<String, CancelToken> _cancelTokens = {};

  @override
  ProviderCapabilities get capabilities => const ProviderCapabilities(
    kind: ProviderKind.lmStudio,
    displayName: 'LM Studio (Local)',
    supportsResume: false,
    supportsStreamingTools: false,
    supportsInteractivePermissions: false,
    supportsCancel: true,
    usesLocalSubscription: true,
  );

  @override
  Future<bool> isAvailable() async {
    try {
      final res = await _dio.get<Object?>('$baseUrl/v1/models');
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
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
    final cancelToken = CancelToken();
    _cancelTokens[request.conversationId] = cancelToken;
    try {
      final res = await _dio.post<Map<String, Object?>>(
        '$baseUrl/v1/chat/completions',
        cancelToken: cancelToken,
        data: {
          if (request.model != null) 'model': request.model,
          'messages': [
            if (request.systemPromptAppend != null)
              {'role': 'system', 'content': request.systemPromptAppend},
            {'role': 'user', 'content': request.prompt},
          ],
          'stream': false,
        },
      );

      final choices = (res.data?['choices'] as List?) ?? const [];
      if (choices.isNotEmpty) {
        final msg = ((choices.first as Map)['message'] as Map?)
            ?.cast<String, Object?>();
        final text = msg?['content'] as String? ?? '';
        if (text.isNotEmpty && !controller.isClosed) {
          controller.add(
            AgentEvent(
              conversationId: request.conversationId,
              kind: AgentEventKind.textDelta,
              text: text,
            ),
          );
        }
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
            kind: cancelToken.isCancelled
                ? AgentEventKind.cancelled
                : AgentEventKind.failed,
            errorMessage: e.toString(),
          ),
        );
        await controller.close();
      }
    } finally {
      _cancelTokens.remove(request.conversationId);
    }
  }

  @override
  Future<void> cancel(String conversationId) async {
    _cancelTokens.remove(conversationId)?.cancel('Cancelled by user');
  }
}
