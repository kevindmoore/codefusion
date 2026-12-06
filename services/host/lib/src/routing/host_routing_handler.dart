import 'package:codefusion_host/src/model_discovery_service.dart';
import 'package:codefusion_host/src/routing/local_model_check.dart';
import 'package:codefusion_host/src/routing/openai_compat_classifier.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:codefusion_host/src/routing/router_unavailable.dart';
import 'package:codefusion_host/src/routing/turn_router.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';

/// Host methods for the Auto-mode router: read/save the endpoint, list the
/// server's models, and send one sample prompt as a connection test.
class HostRoutingHandler {
  HostRoutingHandler({
    required this.configStore,
    OpenAiCompatClassifier? classifier,
    TurnRouter? router,
    Future<List<String>> Function()? openCodeModels,
  }) : classifier = classifier ?? OpenAiCompatClassifier(),
       _openCodeModels =
           openCodeModels ?? ModelDiscoveryService().openCodeModelIds {
    localCheck = LocalModelCheck(listModels: this.classifier.listModels);
    this.router =
        router ??
        TurnRouter(
          configStore: configStore,
          classify: this.classifier.classify,
          localModelServed: localCheck.isServed,
        );
  }

  final RouterConfigStore configStore;
  final OpenAiCompatClassifier classifier;
  final Future<List<String>> Function() _openCodeModels;
  late final LocalModelCheck localCheck;
  late final TurnRouter router;

  /// Smallest context a local model needs to run OpenCode turns.
  static const minLocalContext = 32768;

  static const _testPrompt =
      'Add an optional description field to the Project model and show it '
      'in the projects panel.';

  Future<Map<String, Object?>> handle(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.routerGetConfig:
        return {'config': (await configStore.load()).toJson()};
      case HostMethods.routerSaveConfig:
        final config = RouterEndpointConfig.fromJson(
          (payload['config'] as Map).cast<String, Object?>(),
        );
        final saved = await configStore.save(config);
        localCheck.reset();
        return {'config': saved.toJson()};
      case HostMethods.routerLocalModels:
        // OpenCode models the router's server can run: candidates for
        // Auto's local model.
        final config = _configFrom(payload) ?? await configStore.load();
        RouterConfigStore.validate(config);
        if (config.baseUrl.trim().isEmpty) {
          return {
            'models': const <String>[],
            'error': 'Set the router server URL first',
          };
        }
        final ids = await _openCodeModels();
        if (ids.isEmpty) {
          return {
            'models': const <String>[],
            'error': 'OpenCode is not installed or lists no models',
          };
        }
        localCheck.reset();
        final served = await localCheck.served(config);
        if (served.isEmpty) {
          return {
            'models': const <String>[],
            'error': 'The router server is not reachable or has no models',
          };
        }
        final local = LocalModelCheck.localOf(ids, served);
        if (local.isEmpty) {
          return {
            'models': local,
            'error':
                'OpenCode has no models from this server. Add it as a '
                'provider in OpenCode\'s config.',
          };
        }
        // OpenCode's instructions and tools alone take more than 8k tokens,
        // so a model loaded with a small context fails every turn.
        final loaded = await classifier.loadedContextLengths(config);
        final tooSmall = [
          for (final MapEntry(key: id, value: n) in loaded.entries)
            if (n < minLocalContext &&
                local.any((l) => LocalModelCheck.matches(l, [id])))
              '$id is loaded with $n tokens of context',
        ];
        return {
          'models': local,
          if (tooSmall.isNotEmpty)
            'error':
                '${tooSmall.join('; ')}. OpenCode needs at least '
                '$minLocalContext: reload it with a larger context length.',
        };
      case HostMethods.routerListModels:
        final config = _configFrom(payload) ?? await configStore.load();
        RouterConfigStore.validate(config);
        try {
          return {'models': await classifier.listModels(config)};
        } on DioException catch (e) {
          return {'models': const <String>[], 'error': _short(e)};
        }
      case HostMethods.routerTest:
        final config = _configFrom(payload) ?? await configStore.load();
        if (!config.isConfigured) {
          return {'ok': false, 'error': 'Set a server URL and model first'};
        }
        RouterConfigStore.validate(config);
        final sw = Stopwatch()..start();
        try {
          final c = await classifier.classify(config, prompt: _testPrompt);
          return {
            'ok': true,
            'kind': c.kind,
            'tier': c.tier,
            'reason': c.reason,
            'latencyMs': sw.elapsedMilliseconds,
          };
        } on RouterUnavailable catch (e) {
          return {'ok': false, 'error': e.message};
        }
      default:
        throw UnsupportedError('Unknown router method: $method');
    }
  }

  RouterEndpointConfig? _configFrom(Map<String, Object?> payload) {
    final raw = payload['config'];
    return raw is Map
        ? RouterEndpointConfig.fromJson(raw.cast<String, Object?>())
        : null;
  }

  static String _short(DioException e) =>
      e.type == DioExceptionType.connectionError
      ? 'server not reachable'
      : 'request failed (${e.response?.statusCode ?? e.type.name})';
}
