import 'dart:io';

import 'package:codefusion_host/src/routing/claude_cli_classifier.dart';
import 'package:codefusion_host/src/routing/host_routing_handler.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:codefusion_host/src/routing/router_unavailable.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

import 'fake_router_starter.dart';

const _claude = RouterEndpointConfig();

const _answer = {
  'kind': 'build',
  'tier': 3,
  'confidence': 0.8,
  'reason': 'several layers',
};

const _signedOut =
    '{"type":"result","is_error":true,'
    '"result":"Invalid API key · Please run /login"}';

Matcher _unavailable(String text) => isA<RouterUnavailable>().having(
  (e) => e.message,
  'message',
  contains(text),
);

ClaudeCliClassifier _classifier(
  FakeRouterStarter starter, {
  Duration timeout = ClaudeCliClassifier.defaultTimeout,
  DateTime Function()? clock,
}) => ClaudeCliClassifier(
  executablePath: '/opt/claude',
  startProcess: starter.call,
  environment: const {'HOME': '/Users/me'},
  timeout: timeout,
  clock: clock,
);

void main() {
  group('request size', () {
    test('a huge prompt is cut to the routing limit with a note', () async {
      final starter = FakeRouterStarter(
        () => FakeRouterProcess(stdout: cliResult(_answer)),
      );
      final huge = 'fix this\n${'log line\n' * 50000}';
      await _classifier(starter).classify(_claude, prompt: huge);
      final text = starter.spawns.single.args.last;
      expect(text, startsWith('Request: fix this\n'));
      expect(text.length, lessThan(ClaudeCliClassifier.maxRequestChars + 200));
      expect(text, contains('[Request truncated for routing:'));
    });

    test('a short prompt is sent as is', () {
      expect(ClaudeCliClassifier.routingText('add a test'), 'add a test');
    });

    test('an argument list too long is not "Claude CLI not found"', () async {
      final c = ClaudeCliClassifier(
        executablePath: '/opt/claude',
        startProcess:
            (
              exe,
              args, {
              workingDirectory,
              environment,
              includeParentEnvironment = true,
              runInShell = false,
            }) => throw const ProcessException(
              '/opt/claude',
              [],
              'Argument list too long',
              7,
            ),
      );
      await expectLater(
        c.classify(_claude, prompt: 'p'),
        throwsA(_unavailable(ClaudeCliClassifier.tooLong)),
      );
    });
  });

  test('output held open after the CLI exits still times out', () async {
    final process = FakeRouterProcess(
      stdout: cliResult(_answer),
      holdOutput: true,
    );
    final starter = FakeRouterStarter(() => process);
    await expectLater(
      _classifier(
        starter,
        timeout: const Duration(milliseconds: 50),
      ).classify(_claude, prompt: 'p'),
      throwsA(_unavailable('timed out')),
    );
    expect(process.killed, isNotEmpty);
  });

  group('signed out', () {
    test('is remembered until a decision succeeds', () async {
      var signedIn = false;
      final starter = FakeRouterStarter(
        () => signedIn
            ? FakeRouterProcess(stdout: cliResult(_answer))
            : FakeRouterProcess(stdout: _signedOut, exitCode: 1),
      );
      final c = _classifier(starter);
      expect(c.signedOut, isFalse);
      await expectLater(
        c.classify(_claude, prompt: 'p'),
        throwsA(_unavailable('not signed in')),
      );
      expect(c.signedOut, isTrue);
      signedIn = true;
      await c.classify(_claude, prompt: 'p');
      expect(c.signedOut, isFalse);
    });

    test('is checked again after a while', () async {
      var now = DateTime(2026);
      final c = _classifier(
        FakeRouterStarter(
          () => FakeRouterProcess(stdout: _signedOut, exitCode: 1),
        ),
        clock: () => now,
      );
      await expectLater(c.classify(_claude, prompt: 'p'), throwsA(anything));
      expect(c.signedOut, isTrue);
      now = now.add(ClaudeCliClassifier.signedOutMemory);
      expect(c.signedOut, isFalse);
    });

    test('router.status turns Auto off with a sign-in reason, and a '
        'successful Test turns it back on', () async {
      var signedIn = false;
      final starter = FakeRouterStarter(
        () => signedIn
            ? FakeRouterProcess(stdout: cliResult(_answer))
            : FakeRouterProcess(stdout: _signedOut, exitCode: 1),
      );
      final handler = HostRoutingHandler(
        configStore: RouterConfigStore(null),
        claudeClassifier: _classifier(starter),
      );
      Future<bool> installed(ProviderKind _) async => true;

      expect((await handler.status(installed))['autoAvailable'], isTrue);

      final test = await handler.handle(HostMethods.routerTest, const {});
      expect(test['ok'], isFalse);
      final off = await handler.status(installed);
      expect(off['autoAvailable'], isFalse);
      expect(off['reason'], contains('Sign in to Claude to use Auto'));

      signedIn = true;
      final again = await handler.handle(HostMethods.routerTest, const {});
      expect(again['ok'], isTrue);
      expect((await handler.status(installed))['autoAvailable'], isTrue);
    });

    test('not installed says so without claiming a sign-in check', () async {
      final handler = HostRoutingHandler(configStore: RouterConfigStore(null));
      final off = await handler.status((_) async => false);
      expect(off['autoAvailable'], isFalse);
      expect(off['reason'], contains('Claude Code installed'));
      expect(off['reason'], isNot(contains('signed in')));
    });
  });
}
