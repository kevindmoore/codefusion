import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/routing/openai_compat_classifier.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:codefusion_host/src/routing/routing_table.dart';
import 'package:codefusion_host/src/routing/turn_router.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

const _base = RouterEndpointConfig(
  backend: RouterBackend.local,
  baseUrl: 'http://127.0.0.1:1234/v1',
  model: 'router-model',
);

Future<TurnRouter> _router(
  RouterEndpointConfig config,
  Classification answer, {
  required DateTime Function() now,
}) async {
  final store = RouterConfigStore(null);
  await store.save(config);
  return TurnRouter(
    configStore: store,
    countTrackedFiles: (_) async => 10,
    now: now,
    classify: (c, {required prompt, trackedFiles, earlierRequest}) async =>
        answer,
  );
}

const Classification _design4 = (
  kind: 'design',
  tier: 4,
  confidence: 0.9,
  reason: 'r',
);

Future<RoutingDecision> _decide(TurnRouter r) =>
    r.decide(conversationId: 'c', prompt: 'p', workingDirectory: '/tmp');

void main() {
  group('RoutingCells / RoutingTable', () {
    test('user edits override cell by cell; bad cells fall back', () {
      final t = RoutingTable({
        'question': ['sonnet:low', 'bogus', 'opus:max', 'opus:high'],
      });
      expect(t.cells['question'], [
        'sonnet:low',
        'claudeCode/sonnet:medium',
        'opus:max',
        'opus:high',
      ]);
      expect(t.cells['build'], RoutingCells.defaults['build']);
      final r = t.resolve('question', 1, allowFable: true).target;
      expect(
        (r.provider, r.model, r.effort),
        (ProviderKind.claudeCode, 'sonnet', 'low'),
      );
    });

    test('cells can name any provider and model', () {
      expect(RoutingCells.parse('codex/gpt-6.2-sol:high'), (
        provider: ProviderKind.codex,
        model: 'gpt-6.2-sol',
        effort: 'high',
      ));
      // Model ids may contain '/' and ':'; effort is optional.
      expect(RoutingCells.parse('openCode/google/gemini-4-argon'), (
        provider: ProviderKind.openCode,
        model: 'google/gemini-4-argon',
        effort: null,
      ));
      expect(RoutingCells.parse('lmStudio/qwen:14b:low')?.model, 'qwen:14b');
      // Claude cells need a known Claude model and an effort.
      expect(RoutingCells.parse('gpt:high'), isNull);
      expect(RoutingCells.parse('claudeCode/opus'), isNull);
      expect(RoutingCells.parse(''), isNull);
    });

    test('effort is fitted to what each provider accepts', () {
      final t = RoutingTable({
        'build': [
          'antigravity/gemini-4-neon:max',
          'lmStudio/local-model:high',
          'codex/gpt-6.2-sol:xhigh',
          'opus:xhigh',
        ],
      });
      RoutingTarget at(int tier) =>
          t.resolve('build', tier, allowFable: false).target;
      expect(
        (at(1).provider, at(1).effort),
        (ProviderKind.antigravity, 'high'),
      );
      expect(at(2).effort, isNull);
      expect((at(3).provider, at(3).effort), (ProviderKind.codex, 'xhigh'));
    });

    test('diff keeps only rows that differ from the defaults', () {
      final edited = RoutingCells.effective({
        'debug': ['haiku:low', 'sonnet:high', 'opus:high', 'fable:high'],
      });
      expect(RoutingCells.diff(edited).keys, ['debug']);
      expect(RoutingCells.diff(RoutingCells.defaults), isEmpty);
    });
  });

  group('Cross-provider routing', () {
    test('a cell naming another provider routes there', () async {
      final r = await _router(
        _base.copyWith(
          routingTable: {
            'design': [
              'sonnet:medium',
              'opus:high',
              'opus:high',
              'codex/gpt-6.2-sol:high',
            ],
          },
        ),
        _design4,
        now: () => DateTime(2026, 12, 3),
      );
      final d = await _decide(r);
      expect(
        (d.provider, d.model, d.effort),
        (ProviderKind.codex, 'gpt-6.2-sol', 'high'),
      );
      expect(d.summary, startsWith('Auto → Codex gpt-6.2-sol · high'));
    });

    test('an unavailable provider falls back to the default cell', () async {
      final r = await _router(
        _base.copyWith(
          routingTable: {
            'design': [
              'sonnet:medium',
              'opus:high',
              'opus:high',
              'codex/x:high',
            ],
          },
        ),
        _design4,
        now: () => DateTime(2026, 12, 3),
      );
      final d = await r.decide(
        conversationId: 'c',
        prompt: 'p',
        workingDirectory: '/tmp',
        providerAvailable: (p) => p == ProviderKind.claudeCode,
      );
      expect((d.provider, d.model), (ProviderKind.claudeCode, 'opus'));
      expect(d.note, contains('codex not available'));
    });
  });

  group('Fable daily cap', () {
    test(
      'after the cap, Fable cells use Opus xhigh until the next day',
      () async {
        var clock = DateTime(2026, 12, 3, 9);
        final r = await _router(
          _base.copyWith(allowFable: true, fableDailyCap: 2),
          _design4,
          now: () => clock,
        );
        expect((await _decide(r)).model, 'fable');
        expect((await _decide(r)).model, 'fable');
        final capped = await _decide(r);
        expect((capped.model, capped.effort), ('opus', 'xhigh'));
        expect(capped.note, contains('Fable daily cap'));

        clock = DateTime(2026, 12, 4, 9);
        expect((await _decide(r)).model, 'fable');
      },
    );

    test('cap 0 means no limit', () async {
      final r = await _router(
        _base.copyWith(allowFable: true, fableDailyCap: 0),
        _design4,
        now: () => DateTime(2026, 12, 3),
      );
      for (var i = 0; i < 8; i++) {
        expect((await _decide(r)).model, 'fable');
      }
    });

    test('a saved table edit changes the routed model', () async {
      final r = await _router(
        _base.copyWith(
          routingTable: {
            'design': ['sonnet:medium', 'opus:high', 'opus:high', 'opus:max'],
          },
        ),
        _design4,
        now: () => DateTime(2026, 12, 3),
      );
      final d = await _decide(r);
      expect((d.model, d.effort), ('opus', 'max'));
      expect(d.note, isNull);
    });
  });

  group('RouterConfigStore table validation', () {
    test('rejects unknown kinds, short rows, bad cells and bad caps', () {
      void bad(RouterEndpointConfig c) =>
          expect(() => RouterConfigStore.validate(c), throwsArgumentError);
      bad(
        _base.copyWith(
          routingTable: {
            'chat': ['haiku:low', 'haiku:low', 'haiku:low', 'haiku:low'],
          },
        ),
      );
      bad(
        _base.copyWith(
          routingTable: {
            'build': ['opus:high'],
          },
        ),
      );
      bad(
        _base.copyWith(
          routingTable: {
            'build': ['gpt:high', 'opus:high', 'opus:high', 'opus:high'],
          },
        ),
      );
      bad(_base.copyWith(fableDailyCap: -1));
    });

    test('saves only edited rows to disk', () async {
      final dir = await Directory.systemTemp.createTemp('cf_router_');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/router.json');
      await RouterConfigStore(file).save(
        _base.copyWith(
          routingTable: {
            ...RoutingCells.defaults,
            'build': ['haiku:low', 'sonnet:medium', 'opus:high', 'opus:xhigh'],
          },
        ),
      );
      final json = jsonDecode(await file.readAsString()) as Map;
      expect((json['routingTable'] as Map).keys, ['build']);
      final loaded = await RouterConfigStore(file).load();
      expect(loaded.routingTable['build']!.first, 'haiku:low');
    });
  });
}
