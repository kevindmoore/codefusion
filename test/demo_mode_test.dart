import 'package:codefusion/app/app.dart';
import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/presentation/home_screen.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/services/demo/demo_data.dart';
import 'package:codefusion/services/demo/demo_host_client.dart';
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:codefusion/services/notification_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_host_client.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await getIt.reset();
    configureDependencies();
    // An unpaired phone: not connected, on the default address.
    await getIt.unregister<WorkspaceStore>();
    await getIt.unregister<HostClient>();
    final client = FakeHostClient(connected: false)..failConnects = 1 << 20;
    HomeScreen.isMobileDevice = () => true;
    getIt.registerSingleton<HostClient>(client);
    getIt.registerSingleton<WorkspaceStore>(
      WorkspaceStore(client, notifications: getIt<NotificationService>()),
    );
  });

  testWidgets('a phone can try the demo from the pairing screen, chat, '
      'and leave again', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AppRestarter(child: App()));
    await tester.pumpAndSettle();
    expect(find.text('Pair with your computer'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pairing-demo')));
    await tester.pumpAndSettle();

    expect(isDemoMode, isTrue);
    expect(getIt<HostClient>(), isA<DemoHostClient>());
    expect(find.text('Pair with your computer'), findsNothing);
    expect(find.byKey(const ValueKey('leave-demo')), findsOneWidget);
    expect(await HostEndpointService().loadDemoMode(), isTrue);

    // The sample project is there, and a sent message gets a scripted turn.
    final store = getIt<WorkspaceStore>();
    expect(store.projects.value.map((p) => p.name), contains('weather_app'));
    store.selectedProjectId.value = DemoData.projectId;
    await store.openConversation(DemoData.conversationId);
    await tester.pumpAndSettle();
    await store.sendMessage(DemoData.conversationId, 'Make the header blue');
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    final entries =
        store.messagesByConversation.value[DemoData.conversationId]!;
    expect(entries.last.role, 'assistant');
    expect(entries.last.text, DemoData.reply);
    expect(entries.last.isStreaming, isFalse);
    expect(entries.where((e) => e.role == 'tool'), isNotEmpty);

    // Leaving swaps the real Host back in and forgets the demo. (The tree is
    // replaced before it rebuilds, so nothing dials the real address.)
    await tester.runAsync(leaveDemoForTest);
    await tester.pumpWidget(const SizedBox());
    expect(isDemoMode, isFalse);
    expect(await HostEndpointService().loadDemoMode(), isFalse);
    debugDefaultTargetPlatformOverride = null;
  });
}

Future<void> leaveDemoForTest() => switchHost(demo: false);
