import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/main.dart' as app;
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Walks the phone UI on a simulator or device against the Host on this
/// Mac. Run with the Host token:
///
///   flutter test integration_test/mobile_smoke_test.dart -d `<device>` \
///     --dart-define=CF_HOST_TOKEN=...
///
/// Prints `STEP:<name>` and holds the screen a few seconds at each step, so
/// a script can take a screenshot (`xcrun simctl io <id> screenshot`).
const _token = String.fromEnvironment('CF_HOST_TOKEN');
const _hostUrl = String.fromEnvironment(
  'CF_HOST_URL',
  defaultValue: 'ws://127.0.0.1:7420',
);

Future<void> _settle(WidgetTester tester, [int ms = 1500]) async {
  for (var waited = 0; waited < ms; waited += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _step(WidgetTester tester, String name) async {
  // ignore: avoid_print
  print('STEP:$name');
  await _settle(tester, 2500);
}

Future<bool> _tapIfShown(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) return false;
  await tester.tap(finder.first);
  await _settle(tester);
  return true;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('phone: pair, browse, banner, unpair', (tester) async {
    // Start as a fresh install: nothing paired.
    await (await SharedPreferences.getInstance()).clear();
    await HostEndpointService.defaultSecureStorage.deleteAll();

    await app.main();
    await _settle(tester, 4000);
    await _tapIfShown(tester, find.text('Allow'));

    expect(find.text('Pair with your Mac'), findsOneWidget);
    await _step(tester, '01_onboarding');

    await tester.tap(find.text('Enter address instead'));
    await _settle(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Host URL'),
      _hostUrl,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Access token'),
      _token,
    );
    await _step(tester, '02_address_dialog');
    await tester.tap(find.text('Save & Connect'));
    await _settle(tester, 6000);

    final store = getIt<WorkspaceStore>();
    expect(
      store.isConnected.value,
      isTrue,
      reason: '${store.connectionError.value}',
    );
    expect(find.text('Pair with your Mac'), findsNothing);
    await _step(tester, '03_connected_chat');

    await tester.tap(find.text('Projects'));
    await _settle(tester, 2500);
    await _step(tester, '04_projects');

    // Pull to refresh.
    await tester.timedDrag(
      find.byType(Scrollable).first,
      const Offset(0, 260),
      const Duration(milliseconds: 600),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _step(tester, '05_pull_to_refresh');
    await _settle(tester, 2000);

    await tester.tap(find.text('More'));
    await _settle(tester);
    expect(find.text('Terminal'), findsNothing);
    await _step(tester, '06_more_sheet');

    await tester.tap(find.text('Files'));
    await _settle(tester, 3000);
    await _step(tester, '07_files');
    for (final name in ['pubspec.yaml', 'README.md', 'AGENTS.md']) {
      if (await _tapIfShown(tester, find.text(name))) {
        await _settle(tester, 2000);
        await _step(tester, '08_file_viewer');
        // One back arrow (the panel's), not a second one in the app bar.
        expect(find.byType(BackButton), findsNothing);
        expect(find.byTooltip('Back to files'), findsOneWidget);
        await _tapIfShown(tester, find.byTooltip('Back to files'));
        await _step(tester, '09_back_to_tree');
        break;
      }
    }

    await tester.tap(find.text('Chat'));
    await _settle(tester);
    // The banner's states, set directly: dropping the real socket from a
    // test isn't possible without restarting the Host.
    store.isConnected.value = false;
    store.connectionError.value = 'Could not reach the Host.';
    await _step(tester, '10_banner_offline');
    store.isRediscovering.value = true;
    await _step(tester, '11_banner_tunnel');
    store.isRediscovering.value = false;
    store.isConnected.value = true;
    store.connectionError.value = null;
    await _settle(tester);

    await tester.tap(find.byTooltip('Workspace Actions'));
    await _settle(tester);
    await tester.tap(find.text('Settings'));
    await _settle(tester, 2000);
    await _step(tester, '12_settings');

    await tester.tap(find.byKey(const ValueKey('settings-unpair')));
    await _settle(tester);
    await _step(tester, '13_unpair_confirm');
    await tester.tap(find.widgetWithText(FilledButton, 'Unpair'));
    await _settle(tester, 2500);
    expect(find.text('Pair with your Mac'), findsOneWidget);
    await _step(tester, '14_unpaired');
  });
}
