import 'dart:io';

import 'package:codefusion_host/src/routing/openai_compat_classifier.dart';
import 'package:codefusion_host/src/routing/provider_limit_checker.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:codefusion_host/src/routing/turn_router.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late RouterConfigStore configStore;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('cf_auto_limit_');
    configStore = RouterConfigStore(File('${dir.path}/router.json'));
    await configStore.save(
      const RouterEndpointConfig(
        backend: RouterBackend.claude,
        claudeModel: 'haiku',
      ),
    );
  });

  tearDown(() => dir.deleteSync(recursive: true));

  Future<Classification> classifyAs(String kind, int tier) async =>
      (kind: kind, tier: tier, confidence: 0.9, reason: 'test');

  test('switches away from Claude when Claude is low on limits', () async {
    final now = DateTime.utc(2026, 12, 8, 20, 0);
    final checker = ProviderLimitChecker(
      now: () => now,
      readReport: (p) async => switch (p) {
        ProviderKind.claudeCode => ProviderUsageReport(
          provider: p,
          label: 'Claude',
          limits: [
            ProviderLimit(
              name: '5-hour',
              used: 0.95,
              resetsAt: now.add(const Duration(hours: 2)),
            ),
          ],
        ),
        ProviderKind.codex => ProviderUsageReport(
          provider: p,
          label: 'Codex',
          limits: [
            ProviderLimit(
              name: '5-hour',
              used: 0.25,
              resetsAt: now.add(const Duration(hours: 3)),
            ),
          ],
        ),
        _ => ProviderUsageReport(provider: p, label: p.name),
      },
    );

    final router = TurnRouter(
      configStore: configStore,
      classify: (_, {required prompt, trackedFiles, earlierRequest}) =>
          classifyAs('build', 3),
      countTrackedFiles: (_) async => 50,
      limitChecker: checker,
    );

    final decision = await router.decide(
      conversationId: 'c1',
      prompt: 'Refactor the diff viewer',
      workingDirectory: dir.path,
    );

    expect(decision.provider, ProviderKind.codex);
    expect(decision.model, 'gpt-6.2-sol');
    expect(decision.note, contains('low on limits (95% used)'));
    expect(decision.note, contains('switched to codex/gpt-6.2-sol'));
  });

  test(
    'skips unavailable providers and switches to next with headroom',
    () async {
      final now = DateTime.utc(2026, 12, 8, 20, 0);
      final checker = ProviderLimitChecker(
        now: () => now,
        readReport: (p) async => switch (p) {
          ProviderKind.claudeCode => ProviderUsageReport(
            provider: p,
            label: 'Claude',
            limits: [
              ProviderLimit(
                name: 'Weekly',
                used: 0.92,
                resetsAt: now.add(const Duration(days: 2)),
              ),
            ],
          ),
          ProviderKind.antigravity => ProviderUsageReport(
            provider: p,
            label: 'Antigravity',
            limits: [
              ProviderLimit(
                name: '5-hour',
                group: 'Gemini models',
                used: 0.15,
                resetsAt: now.add(const Duration(hours: 4)),
              ),
            ],
          ),
          _ => ProviderUsageReport(provider: p, label: p.name),
        },
      );

      final router = TurnRouter(
        configStore: configStore,
        classify: (_, {required prompt, trackedFiles, earlierRequest}) =>
            classifyAs('build', 3),
        countTrackedFiles: (_) async => 50,
        limitChecker: checker,
      );

      final decision = await router.decide(
        conversationId: 'c1',
        prompt: 'Add dark mode',
        workingDirectory: dir.path,
        providerAvailable: (p) => p != ProviderKind.codex,
      );

      expect(decision.provider, ProviderKind.antigravity);
      expect(decision.model, 'gemini-4-hydrogen');
      expect(decision.effort, 'high');
    },
  );

  test('ignores expired limit windows whose resetsAt is in the past', () async {
    final now = DateTime.utc(2026, 12, 8, 20, 0);
    final checker = ProviderLimitChecker(
      now: () => now,
      readReport: (p) async => ProviderUsageReport(
        provider: p,
        label: 'Claude',
        limits: [
          ProviderLimit(
            name: '5-hour',
            used: 0.99,
            resetsAt: now.subtract(const Duration(minutes: 10)),
          ),
        ],
      ),
    );

    final router = TurnRouter(
      configStore: configStore,
      classify: (_, {required prompt, trackedFiles, earlierRequest}) =>
          classifyAs('build', 3),
      countTrackedFiles: (_) async => 50,
      limitChecker: checker,
    );

    final decision = await router.decide(
      conversationId: 'c1',
      prompt: 'Fix typo',
      workingDirectory: dir.path,
    );

    expect(decision.provider, ProviderKind.claudeCode);
    expect(decision.model, 'opus');
    expect(decision.note, isNull);
  });

  test('matches Antigravity model family groups independently', () async {
    final now = DateTime.utc(2026, 12, 8, 20, 0);
    final checker = ProviderLimitChecker(
      now: () => now,
      readReport: (p) async => ProviderUsageReport(
        provider: p,
        label: 'Antigravity',
        limits: [
          ProviderLimit(
            name: '5-hour',
            group: 'Gemini models',
            used: 0.96,
            resetsAt: now.add(const Duration(hours: 2)),
          ),
          ProviderLimit(
            name: '5-hour',
            group: 'Claude models',
            used: 0.10,
            resetsAt: now.add(const Duration(hours: 2)),
          ),
        ],
      ),
    );

    expect(
      await checker.lowLimitUsed((
        provider: ProviderKind.antigravity,
        model: 'gemini-4-neon',
        effort: 'medium',
      )),
      0.96,
    );
    expect(
      await checker.lowLimitUsed((
        provider: ProviderKind.antigravity,
        model: 'claude-sonnet-5-5',
        effort: 'medium',
      )),
      isNull,
    );
  });

  test('keeps original target when every available provider is low', () async {
    final now = DateTime.utc(2026, 12, 8, 20, 0);
    final checker = ProviderLimitChecker(
      now: () => now,
      readReport: (p) async => ProviderUsageReport(
        provider: p,
        label: p.name,
        limits: [
          ProviderLimit(
            name: '5-hour',
            used: 0.94,
            resetsAt: now.add(const Duration(hours: 1)),
          ),
        ],
      ),
    );

    final router = TurnRouter(
      configStore: configStore,
      classify: (_, {required prompt, trackedFiles, earlierRequest}) =>
          classifyAs('build', 2),
      countTrackedFiles: (_) async => 50,
      limitChecker: checker,
    );

    final decision = await router.decide(
      conversationId: 'c1',
      prompt: 'Update styles',
      workingDirectory: dir.path,
    );

    expect(decision.provider, ProviderKind.claudeCode);
    expect(decision.model, 'sonnet');
    expect(decision.note, contains('no alternative with headroom available'));
  });

  test(
    'caches live CLI reports within cacheTtl and fails open on error',
    () async {
      var current = DateTime.utc(2026, 12, 8, 20, 0);
      var codexCalls = 0;
      final checker = ProviderLimitChecker(
        now: () => current,
        cacheTtl: const Duration(minutes: 2),
        readReport: (p) async {
          if (p == ProviderKind.codex) {
            codexCalls++;
            return ProviderUsageReport(
              provider: p,
              label: 'Codex',
              limits: [
                ProviderLimit(
                  name: '5-hour',
                  used: 0.93,
                  resetsAt: current.add(const Duration(hours: 1)),
                ),
              ],
            );
          }
          throw StateError('cli unavailable');
        },
      );

      const codexTarget = (
        provider: ProviderKind.codex,
        model: 'gpt-6.2-sol',
        effort: 'medium',
      );
      expect(await checker.lowLimitUsed(codexTarget), 0.93);
      expect(await checker.lowLimitUsed(codexTarget), 0.93);
      expect(codexCalls, 1);

      // Past TTL: refreshes.
      current = current.add(const Duration(minutes: 3));
      expect(await checker.lowLimitUsed(codexTarget), 0.93);
      expect(codexCalls, 2);

      // Errors fail open (treated as not known to be low).
      expect(
        await checker.lowLimitUsed((
          provider: ProviderKind.antigravity,
          model: 'gemini-4-neon',
          effort: 'medium',
        )),
        isNull,
      );
    },
  );
}
