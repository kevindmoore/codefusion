import 'dart:async';

import 'package:codefusion/app/app_theme.dart';
import 'package:codefusion/features/conversation/conversation_composer.dart';
import 'package:codefusion/features/home/presentation/host_connection_banner.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/pairing_onboarding.dart';
import 'package:codefusion/features/settings/settings_panel.dart';
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:codefusion/services/network_watcher.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_host_client.dart';

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(body: child),
);

void _onAndroid() {
  debugDefaultTargetPlatformOverride = TargetPlatform.android;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
}

void main() {
  group('NetworkWatcher', () {
    late StreamController<List<ConnectivityResult>> changes;
    late int calls;
    late NetworkWatcher watcher;

    setUp(() {
      changes = StreamController<List<ConnectivityResult>>();
      calls = 0;
      watcher = NetworkWatcher(
        changes: changes.stream,
        onNetworkChanged: () async => calls++,
      )..start();
    });

    tearDown(() => watcher.dispose());

    Future<void> emit(List<ConnectivityResult> r) async {
      changes.add(r);
      await Future<void>.delayed(Duration.zero);
    }

    test('the first report is the starting point, not a change', () async {
      await emit([ConnectivityResult.wifi]);
      expect(calls, 0);
    });

    test('Wi-Fi to cellular and back each check the connection', () async {
      await emit([ConnectivityResult.wifi]);
      await emit([ConnectivityResult.mobile]);
      expect(calls, 1);
      await emit([ConnectivityResult.wifi]);
      expect(calls, 2);
    });

    test('going offline or repeating the same network does nothing', () async {
      await emit([ConnectivityResult.wifi]);
      await emit([ConnectivityResult.wifi]);
      await emit([ConnectivityResult.none]);
      expect(calls, 0);
      // Back online counts as a change.
      await emit([ConnectivityResult.mobile]);
      expect(calls, 1);
    });
  });

  test('isLoopback recognizes this-device addresses only', () {
    expect(
      HostEndpointService.isLoopback(Uri.parse('ws://127.0.0.1:7420')),
      isTrue,
    );
    expect(
      HostEndpointService.isLoopback(Uri.parse('ws://localhost:7420')),
      isTrue,
    );
    expect(
      HostEndpointService.isLoopback(Uri.parse('wss://a.trycloudflare.com')),
      isFalse,
    );
    expect(
      HostEndpointService.isLoopback(Uri.parse('ws://192.168.1.4:7420')),
      isFalse,
    );
  });

  group('pairing state', () {
    test('a phone on the default address needs pairing; a Mac never', () {
      final store = WorkspaceStore(FakeHostClient(connected: false));
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      expect(store.needsPairing.value, isFalse);
      debugDefaultTargetPlatformOverride = null;

      _onAndroid();
      final phone = WorkspaceStore(FakeHostClient(connected: false));
      expect(phone.needsPairing.value, isTrue);
    });

    test('a token on 127.0.0.1 (simulator, adb reverse) counts as paired', () {
      _onAndroid();
      final client = FakeHostClient(connected: false)..accessToken = 'tok';
      final store = WorkspaceStore(client);
      expect(store.needsPairing.value, isFalse);
      expect(store.isPaired, isTrue);
    });

    test('unpair forgets the Mac and returns to the pairing screen', () async {
      _onAndroid();
      final client = HostClient(
        Uri.parse('wss://mac.example.com'),
        accessToken: 'secret',
        hostKey: 'key',
        alternateUris: [Uri.parse('wss://relay.example.com')],
        heartbeatInterval: null,
      );
      final store = WorkspaceStore(client);
      expect(store.needsPairing.value, isFalse);

      await store.unpair();

      expect(client.accessToken, isNull);
      expect(client.hostKey, isNull);
      expect(client.alternateUris, isEmpty);
      expect(store.hostUri.value, Uri.parse(HostEndpointService.defaultUrl));
      expect(store.needsPairing.value, isTrue);
    });
  });

  testWidgets('the pairing screen offers Scan QR Code and a typed address', (
    tester,
  ) async {
    _onAndroid();
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = WorkspaceStore(FakeHostClient(connected: false));
    await tester.pumpWidget(_app(PairingOnboarding(store: store)));

    expect(find.text('Pair with your computer'), findsOneWidget);
    expect(find.text('Scan QR Code'), findsOneWidget);
    expect(find.text('Enter address instead'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('connection banner', () {
    Future<WorkspaceStore> pumpBanner(
      WidgetTester tester,
      FakeHostClient client,
    ) async {
      _onAndroid();
      await client.setUri(Uri.parse('wss://mac.example.com'));
      final store = WorkspaceStore(client);
      await tester.pumpWidget(_app(HostConnectionBanner(store: store)));
      return store;
    }

    testWidgets('hidden while connected', (tester) async {
      final store = await pumpBanner(tester, FakeHostClient());
      store.isConnected.value = true;
      await tester.pump();
      expect(
        find.byKey(const ValueKey('host-connection-banner')),
        findsNothing,
      );
    });

    testWidgets('says when the tunnel is being looked up', (tester) async {
      final store = await pumpBanner(tester, FakeHostClient(connected: false));
      store.isRediscovering.value = true;
      await tester.pump();
      expect(find.textContaining('tunnel moved'), findsOneWidget);
    });

    testWidgets('unreachable shows Retry, which reconnects', (tester) async {
      final client = FakeHostClient(connected: false);
      final store = await pumpBanner(tester, client);
      store.connectionError.value = 'Could not reach the Host.';
      await tester.pump();
      expect(find.textContaining("Can't reach your computer"), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
      expect(client.isConnected, isTrue);
      expect(store.isConnected.value, isTrue);
      expect(
        find.byKey(const ValueKey('host-connection-banner')),
        findsNothing,
      );
    });
  });

  testWidgets('Settings on a paired phone can unpair after confirming', (
    tester,
  ) async {
    _onAndroid();
    final client = FakeHostClient();
    await client.setUri(Uri.parse('wss://mac.example.com'));
    final store = WorkspaceStore(client);
    await tester.pumpWidget(_app(SettingsPanel(store: store)));

    await tester.tap(find.byKey(const ValueKey('settings-unpair')));
    await tester.pumpAndSettle();
    expect(find.text('Unpair from this computer?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Unpair'));
    await tester.pumpAndSettle();

    expect(store.hostUri.value, Uri.parse(HostEndpointService.defaultUrl));
    expect(find.byKey(const ValueKey('settings-unpair')), findsNothing);
  });

  group('composer actions while a turn runs', () {
    Future<void> pumpComposer(WidgetTester tester, double width) async {
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.bottomCenter,
            child: ConversationComposer(
              controller: controller,
              attachedPaths: const [],
              pickers: const Text('Claude · Sonnet · High effort'),
              onAttach: () {},
              onRemoveAttachment: (_) {},
              onSubmit: () {},
              onQueue: () {},
              onStop: () {},
              compact: true,
            ),
          ),
        ),
      );
    }

    testWidgets('a narrow phone shows icons, not labels', (tester) async {
      await pumpComposer(tester, 360);
      expect(find.text('Stop'), findsNothing);
      expect(find.text('Queue'), findsNothing);
      expect(find.text('Send now'), findsNothing);
      expect(find.byKey(const ValueKey('composer-stop')), findsOneWidget);
      expect(find.byKey(const ValueKey('composer-queue')), findsOneWidget);
      expect(find.byKey(const ValueKey('composer-send')), findsOneWidget);
      expect(find.byTooltip('Stop the agent now'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a wide window keeps the labels', (tester) async {
      await pumpComposer(tester, 900);
      expect(find.text('Stop'), findsOneWidget);
      expect(find.text('Queue'), findsOneWidget);
      expect(find.text('Send now'), findsOneWidget);
    });
  });
}
