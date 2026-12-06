import 'dart:async';
import 'dart:convert';

import 'package:codefusion_host/src/routing/router_unavailable.dart';
import 'package:codefusion_host/src/routing/routing_table.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';

/// What the router model said about one request.
typedef Classification = ({
  String kind,
  int tier,
  double confidence,
  String reason,
});

/// Asks any OpenAI-compatible server (LM Studio, Ollama `/v1`, llama.cpp,
/// vLLM, ...) to classify a request. No vendor-specific code paths.
///
/// The prompt and schema are the ones measured in `research/router_spike`.
class OpenAiCompatClassifier {
  OpenAiCompatClassifier({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  /// Endpoints that rejected `response_format`; later calls skip it.
  final Set<String> _noSchema = {};

  static const systemPrompt = '''
You route coding-assistant requests by the kind of work and how much work they
need. Judge the work implied, not how long or emphatic the message is.

Kinds:
question = asks about the code or project; no change requested. A question
    asking for options, trade-offs, advice or how to approach something is
    design, not question.
mechanical = a change fully specified by the request (typo, rename, label,
    setting value).
build = implement, extend, refactor or migrate code, UI or tests.
debug = find and fix the cause of a bug, crash, slowness or flaky behavior,
    including "why is X happening" about a defect.
design = architecture, redesign, system design, planning or review where the
    approach itself must be decided.

Tiers:
1 = a short factual question answered by reading one or two files, or a
    trivial edit in one spot (typo, rename, label).
2 = routine change in one area (small feature, focused bug fix, one test), or
    a question that needs reading across several files.
3 = multi-file change, debugging an unclear cause, or a feature touching
    several layers.
4 = broad refactor, architecture or design change, migration across the whole
    codebase, or security-critical work.

Use the project size: the same request is more work in a larger codebase.
A short reply, an attachment (a path starting with @/) or "here is the
screenshot" continues the earlier work: judge it by the earlier request shown
under "Earlier request", not by its own length.
Reply with JSON only:
{"kind": "<kind>", "tier": 1-4, "confidence": 0-1, "reason": "<= 10 words"}.''';

  static const _schema = {
    'type': 'json_schema',
    'json_schema': {
      'name': 'route',
      'strict': true,
      'schema': {
        'type': 'object',
        'properties': {
          'kind': {'type': 'string', 'enum': RoutingTable.kinds},
          'tier': {
            'type': 'integer',
            'enum': [1, 2, 3, 4],
          },
          'confidence': {'type': 'number'},
          'reason': {'type': 'string', 'maxLength': 60},
        },
        'required': ['kind', 'tier', 'confidence', 'reason'],
        'additionalProperties': false,
      },
    },
  };

  Options _options(RouterEndpointConfig config) {
    final timeout = Duration(milliseconds: config.timeoutMs);
    final key = config.apiKey?.trim() ?? '';
    return Options(
      sendTimeout: timeout,
      receiveTimeout: timeout,
      headers: {if (key.isNotEmpty) 'Authorization': 'Bearer $key'},
    );
  }

  String _base(RouterEndpointConfig config) =>
      config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  /// Model ids the server lists at `/models`.
  Future<List<String>> listModels(RouterEndpointConfig config) async {
    final res = await _dio.get<Object?>(
      '${_base(config)}/models',
      options: _options(config),
    );
    final data = res.data is String ? jsonDecode(res.data as String) : res.data;
    final items = (data as Map)['data'] as List? ?? const [];
    return [
      for (final m in items)
        if (m is Map && m['id'] is String) m['id'] as String,
    ];
  }

  /// Context length each loaded model was loaded with, from LM Studio's own
  /// `/api/v0/models`. Empty for other servers or when it can't be read.
  Future<Map<String, int>> loadedContextLengths(
    RouterEndpointConfig config,
  ) async {
    try {
      final root = _base(config).replaceAll(RegExp(r'/v1$'), '');
      final res = await _dio.get<Object?>(
        '$root/api/v0/models',
        options: _options(config),
      );
      final data = res.data is String
          ? jsonDecode(res.data as String)
          : res.data;
      final items = (data as Map)['data'] as List? ?? const [];
      return {
        for (final m in items)
          if (m is Map &&
              m['id'] is String &&
              m['state'] == 'loaded' &&
              m['loaded_context_length'] is int)
            m['id'] as String: m['loaded_context_length'] as int,
      };
    } catch (_) {
      return const {};
    }
  }

  /// Classifies [prompt]. Throws [RouterUnavailable] with a user-facing
  /// message when the server is unreachable, slow, or returns unusable output.
  Future<Classification> classify(
    RouterEndpointConfig config, {
    required String prompt,
    int? trackedFiles,
    String? earlierRequest,
  }) async {
    final base = _base(config);
    final body = <String, Object?>{
      'model': config.model,
      'temperature': 0,
      'max_tokens': 120,
      'messages': [
        {'role': 'system', 'content': systemPrompt},
        {
          'role': 'user',
          'content':
              '${trackedFiles == null ? '' : 'Project: $trackedFiles tracked files.\n'}'
              '${earlierRequest == null ? '' : 'Earlier request: $earlierRequest\n'}'
              'Request: $prompt',
        },
      ],
      if (!_noSchema.contains(base)) 'response_format': _schema,
      if (config.reasoningEffort?.trim().isNotEmpty == true)
        'reasoning_effort': config.reasoningEffort!.trim(),
    };
    Response<Object?> res;
    try {
      res = await _post(base, body, config);
    } on DioException catch (e) {
      final code = e.response?.statusCode ?? 0;
      if (code >= 400 && code < 500 && body.containsKey('response_format')) {
        body.remove('response_format');
        try {
          res = await _post(base, body, config);
        } on DioException catch (e2) {
          throw RouterUnavailable(_describe(e2));
        }
        // Only a success without the schema proves the schema was the
        // problem; a transient 4xx must not disable it for good.
        _noSchema.add(base);
      } else {
        throw RouterUnavailable(_describe(e));
      }
    }
    return parse(res.data);
  }

  /// How long a request we've stopped waiting for may keep running.
  static const _backgroundLimit = Duration(minutes: 3);

  /// Waits at most `timeoutMs` for the answer. On expiry the request is NOT
  /// cancelled: a server such as LM Studio loads an unloaded model on demand,
  /// and dropping the connection aborts that load, so the model would never
  /// warm up. The turn falls back now; the model is ready for the next one.
  Future<Response<Object?>> _post(
    String base,
    Map<String, Object?> body,
    RouterEndpointConfig config,
  ) async {
    final request = _dio.post<Object?>(
      '$base/chat/completions',
      data: body,
      options: _options(config).copyWith(receiveTimeout: _backgroundLimit),
    );
    try {
      return await request.timeout(Duration(milliseconds: config.timeoutMs));
    } on TimeoutException {
      throw RouterUnavailable(
        'router timed out (its model may still be loading; try again soon)',
      );
    }
  }

  /// Validates a chat-completions response body. Never trusts the server.
  static Classification parse(Object? data) {
    final json = data is String ? jsonDecode(data) : data;
    final choice = ((json as Map)['choices'] as List).first as Map;
    final message = choice['message'] as Map;
    final content = (message['content'] as String?) ?? '';
    if (content.trim().isEmpty && choice['finish_reason'] == 'length') {
      throw RouterUnavailable(
        'router model is thinking; set reasoning effort to none',
      );
    }
    final match = RegExp(r'\{[\s\S]*\}').firstMatch(content);
    if (match == null) throw RouterUnavailable('router returned no JSON');
    final Map parsed;
    try {
      parsed = jsonDecode(match.group(0)!) as Map;
    } catch (_) {
      throw RouterUnavailable('router returned invalid JSON');
    }
    final kind = parsed['kind'];
    final tier = parsed['tier'];
    if (kind is! String || !RoutingTable.kinds.contains(kind)) {
      throw RouterUnavailable('router returned an unknown kind');
    }
    if (tier is! int || tier < 1 || tier > 4) {
      throw RouterUnavailable('router returned an invalid tier');
    }
    final conf = parsed['confidence'];
    final reason = parsed['reason'];
    return (
      kind: kind,
      tier: tier,
      confidence: conf is num ? conf.toDouble().clamp(0.0, 1.0) : 0.5,
      reason: reason is String
          ? (reason.length > 80 ? reason.substring(0, 80) : reason)
          : '',
    );
  }

  static String _describe(DioException e) => switch (e.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout => 'router timed out',
    DioExceptionType.connectionError => 'router server not reachable',
    DioExceptionType.badResponse =>
      'router returned HTTP ${e.response?.statusCode}',
    _ => 'router request failed',
  };
}
