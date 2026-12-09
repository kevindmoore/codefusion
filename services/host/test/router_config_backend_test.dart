import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/routing/host_routing_handler.dart';
import 'package:codefusion_host/src/routing/router_config_store.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late File file;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cf-router-config');
    file = File('${dir.path}/router.json');
  });
  tearDown(() => dir.delete(recursive: true));

  group('router backend in router.json', () {
    test('no router.json means the Claude router on Haiku', () async {
      final c = await RouterConfigStore(file).load();
      expect(c.backend, RouterBackend.claude);
      expect(c.claudeModel, 'haiku');
      expect(c.isConfigured, isTrue);
      expect(c.routerModel, 'haiku');
    });

    test('an older file with a local server stays local', () async {
      await file.writeAsString(
        jsonEncode({
          'baseUrl': 'http://127.0.0.1:1234/v1',
          'model': 'google/gemma-4-31b-qat',
          'reasoningEffort': 'none',
          'localModel': 'lmstudio/google/gemma-4-31b-qat',
        }),
      );
      final c = await RouterConfigStore(file).load();
      expect(c.backend, RouterBackend.local);
      expect(c.routerModel, 'google/gemma-4-31b-qat');
      expect(c.localModel, 'lmstudio/google/gemma-4-31b-qat');
    });

    test('an older file without a router model uses Claude and keeps the '
        'local coding model', () async {
      await file.writeAsString(
        jsonEncode({
          'baseUrl': 'http://127.0.0.1:1234/v1',
          'localModel': 'lmstudio/qwen',
          'allowFable': true,
        }),
      );
      final c = await RouterConfigStore(file).load();
      expect(c.backend, RouterBackend.claude);
      expect(c.localModel, 'lmstudio/qwen');
      expect(c.baseUrl, 'http://127.0.0.1:1234/v1');
      expect(c.allowFable, isTrue);
    });

    test('a saved backend is written and read back', () async {
      await RouterConfigStore(file).save(
        const RouterEndpointConfig(
          backend: RouterBackend.claude,
          baseUrl: 'http://127.0.0.1:1234/v1',
          model: 'old-router',
        ),
      );
      final json = jsonDecode(await file.readAsString()) as Map;
      expect(json['backend'], 'claude');
      final c = await RouterConfigStore(file).load();
      expect(c.backend, RouterBackend.claude);
      expect(c.model, 'old-router', reason: 'local fields are kept');
    });

    test('an unknown backend in a hand-edited file is ignored', () async {
      await file.writeAsString(jsonEncode({'backend': 'gpt'}));
      final c = await RouterConfigStore(file).load();
      expect(c, const RouterEndpointConfig());
    });

    test('validation checks the Claude model', () {
      for (final bad in ['', '-p', '--bare', 'haiku sonnet', 'a/b']) {
        expect(
          () => RouterConfigStore.validate(
            RouterEndpointConfig(claudeModel: bad),
          ),
          throwsArgumentError,
          reason: bad,
        );
      }
      for (final ok in ['haiku', 'claude-haiku-4-5', 'sonnet[1m]']) {
        RouterConfigStore.validate(RouterEndpointConfig(claudeModel: ok));
      }
    });

    test('a local backend needs a server URL and model', () {
      const local = RouterEndpointConfig(backend: RouterBackend.local);
      expect(local.isConfigured, isFalse);
      expect(
        local
            .copyWith(baseUrl: 'http://127.0.0.1:1/v1', model: 'm')
            .isConfigured,
        isTrue,
      );
    });
  });

  group('router.saveConfig from an app without the backend field', () {
    Future<RouterEndpointConfig> saveOld(RouterBackend stored) async {
      final store = RouterConfigStore(file);
      await store.save(RouterEndpointConfig(backend: stored));
      final handler = HostRoutingHandler(configStore: store);
      // An older app sends every field it knows, but no `backend`.
      await handler.handle(HostMethods.routerSaveConfig, {
        'config': {
          'baseUrl': 'http://127.0.0.1:1234/v1',
          'model': 'google/gemma-4-31b-qat',
          'allowFable': true,
        },
      });
      return RouterConfigStore(file).load();
    }

    test('keeps the stored Claude backend', () async {
      final c = await saveOld(RouterBackend.claude);
      expect(c.backend, RouterBackend.claude);
      expect(c.model, 'google/gemma-4-31b-qat');
      expect(c.allowFable, isTrue);
    });

    test('keeps the stored local backend', () async {
      final c = await saveOld(RouterBackend.local);
      expect(c.backend, RouterBackend.local);
    });

    test('a payload with a backend still sets it', () async {
      final store = RouterConfigStore(file);
      await store.save(const RouterEndpointConfig());
      await HostRoutingHandler(configStore: store)
          .handle(HostMethods.routerSaveConfig, {
            'config': {
              'backend': 'local',
              'baseUrl': 'http://127.0.0.1:1234/v1',
              'model': 'm',
            },
          });
      expect(
        (await RouterConfigStore(file).load()).backend,
        RouterBackend.local,
      );
    });
  });

  group('router.status (is Auto offered?)', () {
    Future<Map<String, Object?>> status(
      RouterEndpointConfig config, {
      required bool claudeInstalled,
    }) async {
      final store = RouterConfigStore(null);
      await store.save(config);
      return HostRoutingHandler(configStore: store)
          .status((p) async => p == ProviderKind.claudeCode && claudeInstalled);
    }

    test('Claude router: available only with Claude installed', () async {
      final on = await status(
        const RouterEndpointConfig(),
        claudeInstalled: true,
      );
      expect(on['autoAvailable'], isTrue);
      expect(on['backend'], 'claude');
      expect(on['routerModel'], 'haiku');
      expect(on['reason'], isNull);

      final off = await status(
        const RouterEndpointConfig(),
        claudeInstalled: false,
      );
      expect(off['autoAvailable'], isFalse);
      expect(off['reason'], contains('Claude Code'));
    });

    test('local router: available only when configured', () async {
      const local = RouterEndpointConfig(backend: RouterBackend.local);
      final off = await status(local, claudeInstalled: true);
      expect(off['autoAvailable'], isFalse);
      expect(off['reason'], contains('local router'));

      final on = await status(
        local.copyWith(baseUrl: 'http://127.0.0.1:1234/v1', model: 'm'),
        claudeInstalled: false,
      );
      expect(on['autoAvailable'], isTrue);
      expect(on['backend'], 'local');
    });
  });
}
