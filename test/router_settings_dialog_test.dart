import 'package:codefusion/features/conversation/auto_router_status.dart';
import 'package:codefusion/features/conversation/conversation_model_picker.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/router_backend_choice.dart';
import 'package:codefusion/features/settings/router_settings_dialog.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

/// Answers the router methods the dialog and the picker use.
class _RouterHost extends FakeHostClient {
  _RouterHost({this.config = const RouterEndpointConfig(), this.status});

  RouterEndpointConfig config;
  Map<String, Object?>? status;
  final saved = <RouterEndpointConfig>[];

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async {
    switch (method) {
      case HostMethods.routerGetConfig:
        return {'config': config.toJson()};
      case HostMethods.routerSaveConfig:
        config = RouterEndpointConfig.fromJson(
          (payload['config'] as Map).cast<String, Object?>(),
        );
        saved.add(config);
        return {'config': config.toJson()};
      case HostMethods.routerStatus:
        return status ?? const {};
    }
    return const {};
  }
}

Future<void> _openDialog(WidgetTester tester, WorkspaceStore store) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showRouterSettingsDialog(context, store),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Conversation _conv({String? model}) {
  final now = DateTime.now().toUtc();
  return Conversation(
    id: 'c1',
    projectId: 'p1',
    title: 'c',
    provider: ProviderKind.claudeCode,
    model: model,
    createdAt: now,
    updatedAt: now,
  );
}

Future<void> _pumpPicker(
  WidgetTester tester,
  WorkspaceStore store,
  Conversation conv,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ConversationModelPicker(store: store, conversation: conv),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('router settings dialog', () {
    testWidgets('defaults to Claude Haiku; local server fields only for '
        'the local router', (tester) async {
      final host = _RouterHost();
      await _openDialog(tester, WorkspaceStore(host));

      expect(find.text(RouterBackendChoice.claudeTitle), findsOneWidget);
      expect(find.text(RouterBackendChoice.localTitle), findsOneWidget);
      expect(find.text('List models'), findsNothing);
      expect(find.text('Timeout (ms)'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('router-backend-local')));
      await tester.pumpAndSettle();
      expect(find.text('List models'), findsOneWidget);
      expect(find.text('Timeout (ms)'), findsOneWidget);
      expect(find.text('Server URL'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('router-server-url')),
        'http://127.0.0.1:1234/v1',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(host.saved.single.backend, RouterBackend.local);
      expect(host.saved.single.baseUrl, 'http://127.0.0.1:1234/v1');
    });

    testWidgets('an existing local router opens on the local choice', (
      tester,
    ) async {
      final host = _RouterHost(
        config: const RouterEndpointConfig(
          backend: RouterBackend.local,
          baseUrl: 'http://127.0.0.1:1234/v1',
          model: 'gemma',
        ),
      );
      await _openDialog(tester, WorkspaceStore(host));
      expect(find.text('List models'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('router-backend-claude')));
      await tester.pumpAndSettle();
      expect(find.text('List models'), findsNothing);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final saved = host.saved.single;
      expect(saved.backend, RouterBackend.claude);
      expect(saved.model, 'gemma', reason: 'local settings are kept');
    });
  });

  group('Auto in the model picker', () {
    testWidgets('is hidden when the Host says no router can run', (
      tester,
    ) async {
      final store = WorkspaceStore(
        _RouterHost(
          status: {
            'autoAvailable': false,
            'backend': 'claude',
            'reason': 'Auto needs Claude Code installed',
          },
        ),
      );
      await AutoRouterStatus.of(store).refresh(force: true);
      await _pumpPicker(tester, store, _conv(model: 'sonnet'));
      await tester.tap(find.text('Claude'));
      await tester.pumpAndSettle();
      expect(find.text('Codex'), findsWidgets);
      expect(find.text('Auto'), findsNothing);
    });

    testWidgets('is offered when the router can run', (tester) async {
      final store = WorkspaceStore(
        _RouterHost(status: {'autoAvailable': true, 'backend': 'claude'}),
      );
      await AutoRouterStatus.of(store).refresh(force: true);
      await _pumpPicker(tester, store, _conv(model: 'sonnet'));
      await tester.tap(find.text('Claude'));
      await tester.pumpAndSettle();
      expect(find.text('Auto'), findsWidgets);
    });

    testWidgets('a conversation already on Auto shows it as unavailable', (
      tester,
    ) async {
      final store = WorkspaceStore(
        _RouterHost(status: {'autoAvailable': false, 'reason': 'no router'}),
      );
      await AutoRouterStatus.of(store).refresh(force: true);
      await _pumpPicker(
        tester,
        store,
        _conv(model: RoutingDecision.autoModelId),
      );
      expect(find.text('Auto (unavailable)'), findsOneWidget);
    });
  });
}
