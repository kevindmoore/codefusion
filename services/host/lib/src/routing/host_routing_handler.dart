import 'package:codefusion_host/src/model_discovery_service.dart';
import 'package:codefusion_host/src/routing/claude_cli_classifier.dart';
import 'package:codefusion_host/src/routing/local_model_check.dart';
import 'package:codefusion_host/src/routing/openai_compat_classifier.dart';
import 'package:codefusion_host/src/routing/provider_limit_checker.dart';
import 'package:codefusion_host/src/routing/router_classifier.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:codefusion_host/src/routing/router_unavailable.dart';
import 'package:codefusion_host/src/routing/turn_router.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';

/// Host methods for the Auto-mode router: read/save the settings, whether
/// Auto can run, list the local server's models, and send one sample
/// prompt as a connection test.
class HostRoutingHandler {
  static const methods = {
    HostMethods.routerGetConfig,
    HostMethods.routerSaveConfig,
    HostMethods.routerListModels,
    HostMethods.routerLocalModels,
    HostMethods.routerTest,
  };

  HostRoutingHandler({
    required this.configStore,
    OpenAiCompatClassifier? classifier,
    ClaudeCliClassifier? claudeClassifier,
    TurnRouter? router,
    ProviderLimitChecker? limitChecker,
    Future<List<String>> Function()? openCodeModels,
  }) : classifier = classifier ?? OpenAiCompatClassifier(),
       _openCodeModels =
           openCodeModels ?? ModelDiscoveryService().openCodeModelIds {
    backends = RouterClassifier(
      local: this.classifier,
      claude: claudeClassifier,
    );
    localCheck = LocalModelCheck(listModels: this.classifier.listModels);
    this.router =
        router ??
        TurnRouter(
          configStore: configStore,
          classify: backends.classify,
          localModelServed: localCheck.isServed,
          limitChecker: limitChecker ?? ProviderLimitChecker(),
        );
  }

  final RouterConfigStore configStore;

  /// The local OpenAI-compatible server's client.
  final OpenAiCompatClassifier classifier;

  /// Classifies with whichever backend the config names.
  late final RouterClassifier backends;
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
        final raw = (payload['config'] as Map).cast<String, Object?>();
        var config = RouterEndpointConfig.fromJson(raw);
        // An app from before the `backend` field sends none: keep the
        // stored backend. Inferring one (local when a URL and model are
        // set) is only for reading an old router.json.
        if (raw['backend'] == null) {
          config = config.copyWith(backend: (await configStore.load()).backend);
        }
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
          final c = await backends.classify(config, prompt: _testPrompt);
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

  /// `router.status`: whether Auto can run, so the app only offers it then.
  /// The Claude router needs the Claude CLI ([isAvailable], cached by the
  /// Host) and must not have just answered "not signed in"; the local one
  /// needs a server URL and model.
  Future<Map<String, Object?>> status(
    Future<bool> Function(ProviderKind) isAvailable,
  ) async {
    final config = await configStore.load();
    final String? reason;
    switch (config.backend) {
      case RouterBackend.claude:
        reason = !config.isConfigured
            ? 'Choose a Claude router model in Settings → Router model'
            : !await isAvailable(ProviderKind.claudeCode)
            ? 'Auto needs Claude Code installed, or a local router '
                  '(Settings → Router model)'
            : backends.claude.signedOut
            ? 'Sign in to Claude to use Auto (run claude, then /login), '
                  'then press Test in Settings → Router model'
            : null;
      case RouterBackend.local:
        reason = config.isConfigured
            ? null
            : 'Set up the local router in Settings → Router model';
    }
    return {
      'autoAvailable': reason == null,
      'backend': config.backend.name,
      'routerModel': config.routerModel,
      'reason': ?reason,
    };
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
