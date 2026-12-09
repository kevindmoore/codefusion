import 'dart:io';

import 'package:codefusion_host/src/routing/openai_compat_classifier.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:codefusion_host/src/routing/router_unavailable.dart';
import 'package:codefusion_host/src/routing/turn_router.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

const _configured = RouterEndpointConfig(
  backend: RouterBackend.local,
  baseUrl: 'http://127.0.0.1:1234/v1',
  model: 'router-model',
);

TurnRouter _router(
  List<Object> answers, {
  RouterEndpointConfig config = _configured,
}) {
  final store = RouterConfigStore(null);
  // Prime the in-memory config without a file.
  store.save(config);
  var i = 0;
  return TurnRouter(
    configStore: store,
    countTrackedFiles: (_) async => 120,
    classify: (c, {required prompt, trackedFiles, earlierRequest}) async {
      final a = answers[i++ % answers.length];
      if (a is Exception) throw a;
      return a as Classification;
    },
  );
}

Classification _c(String kind, int tier, [double conf = 0.9]) =>
    (kind: kind, tier: tier, confidence: conf, reason: 'r');

Future<RoutingDecision> _decide(TurnRouter r, [String conv = 'c1']) =>
    r.decide(conversationId: conv, prompt: 'p', workingDirectory: '/tmp');

void main() {
  group('TurnRouter', () {
    test('maps kind and tier through the default table', () async {
      final r = _router([
        _c('question', 1),
        _c('build', 2),
        _c('build', 3),
        _c('debug', 3),
      ]);
      expect((await _decide(r)).model, 'haiku');
      final build2 = await _decide(r);
      expect((build2.model, build2.effort), ('sonnet', 'medium'));
      final build3 = await _decide(r);
      expect((build3.model, build3.effort), ('opus', 'high'));
      expect((await _decide(r)).model, 'opus');
    });

    test('Fable cells use Opus xhigh unless Fable is allowed', () async {
      final off = await _decide(_router([_c('design', 4)]));
      expect((off.model, off.effort), ('opus', 'xhigh'));
      expect(off.note, contains('Fable off'));
      final on = await _decide(
        _router([
          _c('design', 4),
        ], config: _configured.copyWith(allowFable: true)),
      );
      expect(on.model, 'fable');
      expect(on.note, isNull);
    });

    test('low confidence rounds the tier up', () async {
      final d = await _decide(_router([_c('build', 2, 0.3)]));
      expect(d.tier, 3);
      expect(d.model, 'opus');
      expect(d.note, contains('low confidence'));
    });

    test(
      'a failed turn raises the next turn in that conversation only',
      () async {
        final r = _router([_c('build', 2)]);
        r.recordOutcome('c1', failed: true);
        final raised = await _decide(r, 'c1');
        expect(raised.tier, 3);
        expect(raised.note, contains('last turn failed'));
        expect((await _decide(r, 'c2')).tier, 2);
        r.recordOutcome('c1', failed: false);
        expect((await _decide(r, 'c1')).tier, 2);
      },
    );

    test(
      'router failure falls back to the last decision, else build/2',
      () async {
        final r = _router([
          _c('debug', 3),
          RouterUnavailable('router timed out'),
          RouterUnavailable('router timed out'),
        ]);
        final first = await _decide(r);
        expect(first.fallback, isFalse);
        expect(first.routerModel, 'router-model');
        final second = await _decide(r);
        expect(second.fallback, isTrue);
        expect((second.kind, second.tier, second.model), ('debug', 3, 'opus'));
        expect(second.summary, startsWith('Auto (fallback) → Claude Opus'));
        expect(second.summary, contains('router timed out'));

        final fresh = await _decide(r, 'new-conv');
        expect((fresh.kind, fresh.tier, fresh.model), ('build', 2, 'sonnet'));
      },
    );

    test('not configured falls back without calling a server', () async {
      final d = await _decide(
        _router(
          [],
          config: const RouterEndpointConfig(backend: RouterBackend.local),
        ),
      );
      expect(d.fallback, isTrue);
      expect(d.model, 'sonnet');
      expect(d.note, contains('router not set up'));
    });

    test('summary names model, effort, kind, tier and reason', () {
      const d = RoutingDecision(
        kind: 'build',
        tier: 3,
        model: 'opus',
        effort: 'high',
        reason: 'touches several layers',
      );
      expect(
        d.summary,
        'Auto → Claude Opus · high (build, tier 3): touches several layers',
      );
    });
  });

  group('OpenAiCompatClassifier.parse', () {
    Map<String, Object?> body(String content, [String finish = 'stop']) => {
      'choices': [
        {
          'message': {'content': content},
          'finish_reason': finish,
        },
      ],
    };

    test('accepts valid JSON, including fenced output', () {
      final c = OpenAiCompatClassifier.parse(
        body(
          '```json\n{"kind":"debug","tier":3,"confidence":0.8,"reason":"x"}\n```',
        ),
      );
      expect((c.kind, c.tier, c.confidence), ('debug', 3, 0.8));
    });

    test('rejects unknown kind, bad tier, and explains thinking models', () {
      expect(
        () => OpenAiCompatClassifier.parse(body('{"kind":"poetry","tier":2}')),
        throwsA(isA<RouterUnavailable>()),
      );
      expect(
        () => OpenAiCompatClassifier.parse(body('{"kind":"build","tier":7}')),
        throwsA(isA<RouterUnavailable>()),
      );
      expect(
        () => OpenAiCompatClassifier.parse(body('', 'length')),
        throwsA(
          isA<RouterUnavailable>().having(
            (e) => e.message,
            'message',
            contains('reasoning effort to none'),
          ),
        ),
      );
    });
  });

  group('RouterConfigStore', () {
    test('requires https for a router on another machine', () {
      void check(String url) => RouterConfigStore.validate(
        RouterEndpointConfig(baseUrl: url, model: 'm'),
      );
      expect(() => check('http://192.168.1.5:1234/v1'), throwsArgumentError);
      expect(() => check('ftp://127.0.0.1/v1'), throwsArgumentError);
      check('http://127.0.0.1:1234/v1');
      check('http://localhost:11434/v1');
      check('https://models.example.com/v1');
    });

    test(
      'an attachment follow-up keeps the earlier tier and gets context',
      () async {
        String? seen;
        final store = RouterConfigStore(null);
        await store.save(_configured);
        final answers = [_c('debug', 3), _c('question', 1)];
        final r = TurnRouter(
          configStore: store,
          countTrackedFiles: (_) async => 120,
          classify: (c, {required prompt, trackedFiles, earlierRequest}) async {
            seen = earlierRequest;
            return answers.removeAt(0);
          },
        );
        final first = await r.decide(
          conversationId: 'c',
          prompt: 'The app froze on the Fold, check the logs',
          workingDirectory: '/tmp',
        );
        expect((first.kind, first.tier), ('debug', 3));

        final second = await r.decide(
          conversationId: 'c',
          prompt: '@/Users/k/Downloads/shot.jpeg Here is the screenshot',
          workingDirectory: '/tmp',
          earlierRequest: 'The app froze on the Fold, check the logs',
        );
        expect(seen, 'The app froze on the Fold, check the logs');
        expect((second.kind, second.tier), ('debug', 3));
        expect(second.model, 'opus');
        expect(second.note, contains('attachment continues earlier work'));
      },
    );

    test('a short message without an attachment is not floored', () async {
      final r = _router([_c('debug', 3), _c('question', 1)]);
      await _decide(r);
      final second = await _decide(r);
      expect((second.kind, second.tier), ('question', 1));
    });

    test('saves owner-only JSON and loads it back', () async {
      final dir = await Directory.systemTemp.createTemp('cf_router_');
      try {
        final file = File('${dir.path}/router.json');
        await RouterConfigStore(file)
            .save(_configured.copyWith(apiKey: 'k', reasoningEffort: 'none'));
        final loaded = await RouterConfigStore(file).load();
        expect(loaded.model, 'router-model');
        expect(loaded.reasoningEffort, 'none');
        if (!Platform.isWindows) {
          expect(file.statSync().modeString(), 'rw-------');
        }
      } finally {
        await dir.delete(recursive: true);
      }
    });
  });
}
