import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/routing/openai_compat_classifier.dart';
import 'package:codefusion_host/src/routing/router_unavailable.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  late HttpServer server;
  final bodies = <String>[];
  var mode = 'always400';

  setUp(() async {
    bodies.clear();
    mode = 'always400';
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final body = await utf8.decoder.bind(req).join();
      bodies.add(body);
      final hasSchema = body.contains('response_format');
      req.response.headers.contentType = ContentType.json;
      if (mode == 'always400' || (mode == 'rejectSchema' && hasSchema)) {
        req.response.statusCode = 400;
        req.response.write('{"error":"bad request"}');
      } else {
        req.response.write(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content':
                      '{"kind":"debug","tier":2,"confidence":0.8,"reason":"x"}',
                },
                'finish_reason': 'stop',
              },
            ],
          }),
        );
      }
      await req.response.close();
    });
  });

  tearDown(() => server.close(force: true));

  RouterEndpointConfig config() => RouterEndpointConfig(
    baseUrl: 'http://127.0.0.1:${server.port}/v1',
    model: 'm',
    reasoningEffort: 'none',
  );

  test(
    'a transient 400 does not switch the schema off for later calls',
    () async {
      final c = OpenAiCompatClassifier();
      await expectLater(
        c.classify(config(), prompt: 'p'),
        throwsA(isA<RouterUnavailable>()),
      );
      mode = 'ok';
      await c.classify(config(), prompt: 'p');
      expect(bodies.last, contains('response_format'));
      expect(bodies.last, contains('"reasoning_effort":"none"'));
    },
  );

  test(
    'a slow router times out the turn without dropping the request',
    () async {
      // A server loading its model on demand aborts the load if the client
      // disconnects, so the request must stay open after we give up on it.
      await server.close(force: true);
      final completed = Completer<void>();
      var clientDroppedEarly = false;
      final slow = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => slow.close(force: true));
      slow.listen((req) async {
        await utf8.decoder.bind(req).join();
        var gone = false;
        unawaited(req.response.done.catchError((_) => gone = true));
        await Future<void>.delayed(const Duration(milliseconds: 900));
        clientDroppedEarly = gone;
        req.response.headers.contentType = ContentType.json;
        req.response.write('{"choices":[]}');
        await req.response.close().catchError((_) {});
        completed.complete();
      });

      final c = OpenAiCompatClassifier();
      final started = DateTime.now();
      await expectLater(
        c.classify(
          RouterEndpointConfig(
            baseUrl: 'http://127.0.0.1:${slow.port}/v1',
            model: 'm',
            timeoutMs: 300,
          ),
          prompt: 'p',
        ),
        throwsA(
          isA<RouterUnavailable>().having(
            (e) => e.message,
            'message',
            contains('timed out'),
          ),
        ),
      );
      expect(
        DateTime.now().difference(started).inMilliseconds,
        lessThan(800),
        reason: 'the turn must not wait for the slow router',
      );
      await completed.future.timeout(const Duration(seconds: 3));
      expect(clientDroppedEarly, isFalse);
    },
  );

  test(
    'a server that rejects the schema is remembered after a success',
    () async {
      mode = 'rejectSchema';
      final c = OpenAiCompatClassifier();
      final r = await c.classify(config(), prompt: 'p');
      expect((r.kind, r.tier), ('debug', 2));
      expect(bodies, hasLength(2));
      await c.classify(config(), prompt: 'p');
      expect(bodies, hasLength(3), reason: 'no wasted schema attempt');
      expect(bodies.last, isNot(contains('response_format')));
    },
  );
}
