// Opt-in check against a real router server. Skipped unless
// CODEFUSION_LIVE_ROUTER_URL and CODEFUSION_LIVE_ROUTER_MODEL are set, e.g.
//
//   CODEFUSION_LIVE_ROUTER_URL=http://127.0.0.1:1234/v1 \
//   CODEFUSION_LIVE_ROUTER_MODEL=google/gemma-4-31b-qat \
//   CODEFUSION_LIVE_ROUTER_REASONING=none \
//   dart test test/live_router_test.dart
import 'dart:io';

import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:codefusion_host/src/routing/turn_router.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  final env = Platform.environment;
  final url = env['CODEFUSION_LIVE_ROUTER_URL'];
  final model = env['CODEFUSION_LIVE_ROUTER_MODEL'];
  final skip = url == null || model == null
      ? 'set CODEFUSION_LIVE_ROUTER_URL and CODEFUSION_LIVE_ROUTER_MODEL'
      : false;

  test('real router picks sensible models', () async {
    final store = RouterConfigStore(null);
    await store.save(
      RouterEndpointConfig(
        backend: RouterBackend.local,
        baseUrl: url!,
        model: model!,
        reasoningEffort: env['CODEFUSION_LIVE_ROUTER_REASONING'],
        timeoutMs: 30000,
      ),
    );
    final router = TurnRouter(configStore: store);
    Future<RoutingDecision> pick(String prompt) => router.decide(
      conversationId: prompt,
      prompt: prompt,
      workingDirectory: Directory.current.path,
    );

    final typo = await pick('Fix the typo "Instalation" in the README.');
    final arch = await pick(
      'Redesign the host so one client can control several hosts at once.',
    );
    // A follow-up that only attaches a file must not be routed as a trivial
    // question (it was, and Haiku misread the screenshot).
    const earlier =
        'I lost connection and the screen has a generic icon, no text, and I '
        "can't do anything in the app. Can you check the logs for that?";
    await router.decide(
      conversationId: 'thread',
      prompt: earlier,
      workingDirectory: Directory.current.path,
    );
    final followUp = await router.decide(
      conversationId: 'thread',
      prompt: '@/Users/me/Downloads/shot.jpeg Here is the screenshot',
      workingDirectory: Directory.current.path,
      earlierRequest: earlier,
    );
    stdout
      ..writeln(typo.summary)
      ..writeln(arch.summary)
      ..writeln(followUp.summary);
    expect(followUp.model, isNot('haiku'));
    expect(typo.fallback, isFalse);
    expect(arch.fallback, isFalse);
    expect(typo.model, anyOf('haiku', 'sonnet'));
    expect(arch.model, anyOf('opus', 'fable'));
  }, skip: skip);
}
