import 'package:codefusion_host/src/routing/host_routing_handler.dart';
import 'package:codefusion_host/src/routing/local_model_check.dart';
import 'package:codefusion_host/src/routing/openai_compat_classifier.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:codefusion_host/src/routing/turn_router.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

const _local = 'lmstudio/google/gemma-4-31b-qat';

const _config = RouterEndpointConfig(
  backend: RouterBackend.local,
  baseUrl: 'http://127.0.0.1:1234/v1',
  model: 'google/gemma-4-e2b',
  localModel: _local,
);

Classification _c(String kind, int tier) =>
    (kind: kind, tier: tier, confidence: 0.9, reason: 'r');

Future<TurnRouter> _router(
  List<Classification> answers, {
  RouterEndpointConfig config = _config,
  bool served = true,
}) async {
  final store = RouterConfigStore(null);
  await store.save(config);
  var i = 0;
  return TurnRouter(
    configStore: store,
    countTrackedFiles: (_) async => 10,
    classify: (c, {required prompt, trackedFiles, earlierRequest}) async =>
        answers[i++ % answers.length],
    localModelServed: (c, m) async => served,
  );
}

Future<RoutingDecision> _decide(
  TurnRouter r, {
  bool Function(ProviderKind)? available,
  bool takesOver = false,
}) => r.decide(
  conversationId: 'c1',
  prompt: 'p',
  workingDirectory: '/tmp',
  providerAvailable: available,
  takesOverConversation: takesOver,
);

class _FakeClassifier extends OpenAiCompatClassifier {
  _FakeClassifier(this.served);
  final List<String> served;
  Map<String, int> loaded = const {};
  @override
  Future<List<String>> listModels(RouterEndpointConfig config) async => served;
  @override
  Future<Map<String, int>> loadedContextLengths(
    RouterEndpointConfig config,
  ) async => loaded;
}

void main() {
  group('Local model routing', () {
    test('small turns run on the local model through OpenCode', () async {
      final r = await _router([_c('question', 1), _c('mechanical', 1)]);
      for (var i = 0; i < 2; i++) {
        final d = await _decide(r);
        expect(d.provider, ProviderKind.openCode);
        expect(d.model, _local);
        expect(d.effort, isNull);
        expect(d.note, contains('local model'));
      }
    });

    test('other cells still use the routing table', () async {
      final d = await _decide(await _router([_c('build', 1)]));
      expect((d.provider, d.model), (ProviderKind.claudeCode, 'sonnet'));
    });

    test('off when no local model is chosen', () async {
      final d = await _decide(
        await _router([
          _c('question', 1),
        ], config: _config.copyWith(localModel: '')),
      );
      expect((d.provider, d.model), (ProviderKind.claudeCode, 'haiku'));
    });

    test('uses the table when the server lacks the model', () async {
      final d = await _decide(
        await _router([_c('question', 1)], served: false),
      );
      expect(d.provider, ProviderKind.claudeCode);
      expect(d.note, contains('local model not available'));
    });

    test('uses the table when OpenCode is not available', () async {
      final d = await _decide(
        await _router([_c('question', 1)]),
        available: (p) => p != ProviderKind.openCode,
      );
      expect(d.provider, ProviderKind.claudeCode);
      expect(d.note, contains('OpenCode not available'));
    });

    test(
      'never takes over a conversation running on another provider',
      () async {
        final r = await _router([_c('mechanical', 1)]);
        final d = await _decide(r, takesOver: true);
        expect((d.provider, d.model), (ProviderKind.claudeCode, 'haiku'));
        expect(d.note, contains('runs on another provider'));
        // A new conversation, or one already on OpenCode, still runs locally.
        expect((await _decide(r)).provider, ProviderKind.openCode);
      },
    );

    test('the turn after a failed turn leaves the local model', () async {
      final r = await _router([_c('question', 1)]);
      expect((await _decide(r)).provider, ProviderKind.openCode);
      r.recordOutcome('c1', failed: true);
      final d = await _decide(r);
      expect(d.provider, ProviderKind.claudeCode);
      expect(d.note, contains('last turn failed'));
    });

    test('the user chooses which cells run locally', () async {
      final r = await _router([
        _c('question', 1),
        _c('build', 2),
      ], config: _config.copyWith(localCells: ['build:2']));
      expect((await _decide(r)).provider, ProviderKind.claudeCode);
      expect((await _decide(r)).provider, ProviderKind.openCode);
    });
  });

  group('LocalModelCheck', () {
    test('matches OpenCode ids to the server list', () {
      const served = ['google/gemma-4-31b-qat', 'llama3:latest'];
      expect(LocalModelCheck.matches(_local, served), isTrue);
      expect(LocalModelCheck.matches('ollama/llama3', served), isTrue);
      expect(LocalModelCheck.matches('openai/gpt-6', served), isFalse);
      expect(LocalModelCheck.matches('no-slash', served), isFalse);
      expect(LocalModelCheck.localOf([_local, 'openai/gpt-6'], served), [
        _local,
      ]);
    });

    test('caches the list and treats an unreachable server as empty', () async {
      var calls = 0;
      var now = DateTime(2026);
      var fail = false;
      final check = LocalModelCheck(
        now: () => now,
        listModels: (_) async {
          calls++;
          if (fail) throw StateError('down');
          return ['google/gemma-4-31b-qat'];
        },
      );
      expect(await check.isServed(_config, _local), isTrue);
      expect(await check.isServed(_config, _local), isTrue);
      expect(calls, 1);
      fail = true;
      now = now.add(const Duration(minutes: 1));
      expect(await check.isServed(_config, _local), isFalse);
      expect(calls, 2);
      expect(
        await check.isServed(_config.copyWith(baseUrl: ''), _local),
        isFalse,
      );
    });
  });

  group('router.localModels', () {
    test('lists OpenCode models the router server has', () async {
      final h = HostRoutingHandler(
        configStore: RouterConfigStore(null),
        classifier: _FakeClassifier(['google/gemma-4-31b-qat', 'other']),
        openCodeModels: () async => [_local, 'openai/gpt-6'],
      );
      final res = await h.handle(HostMethods.routerLocalModels, {
        'config': _config.toJson(),
      });
      expect(res['models'], [_local]);
      expect(res['error'], isNull);
    });

    test('warns when the model is loaded with too small a context', () async {
      final h = HostRoutingHandler(
        configStore: RouterConfigStore(null),
        classifier: _FakeClassifier(['google/gemma-4-31b-qat'])
          ..loaded = {'google/gemma-4-31b-qat': 8192},
        openCodeModels: () async => [_local],
      );
      final res = await h.handle(HostMethods.routerLocalModels, {
        'config': _config.toJson(),
      });
      expect(res['models'], [_local]);
      expect(res['error'], contains('loaded with 8192 tokens'));
    });

    test('says why when nothing is found', () async {
      final h = HostRoutingHandler(
        configStore: RouterConfigStore(null),
        classifier: _FakeClassifier(['google/gemma-4-31b-qat']),
        openCodeModels: () async => const [],
      );
      final res = await h.handle(HostMethods.routerLocalModels, {
        'config': _config.toJson(),
      });
      expect(res['models'], isEmpty);
      expect(res['error'], contains('OpenCode'));
    });
  });

  test('validation rejects bad local settings', () {
    expect(
      () => RouterConfigStore.validate(_config.copyWith(localModel: 'gemma')),
      throwsArgumentError,
    );
    expect(
      () => RouterConfigStore.validate(
        _config.copyWith(localCells: ['question:5']),
      ),
      throwsArgumentError,
    );
    expect(
      () =>
          RouterConfigStore.validate(_config.copyWith(localCells: ['chat:1'])),
      throwsArgumentError,
    );
    RouterConfigStore.validate(_config);
  });
}
