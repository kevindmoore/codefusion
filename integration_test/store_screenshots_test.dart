import 'dart:io' show Platform;

import 'package:codefusion/app/di.dart';
import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/main.dart' as app;
import 'package:codefusion/services/demo/demo_data.dart';
import 'package:codefusion/services/host_endpoint_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Store screenshots: starts as a fresh install, opens the demo from the
/// pairing screen and walks its sample project. Run through
/// tools/flutter_multi_screenshots.sh, which saves each takeScreenshot() as
/// `<output>/<platform>/<device>/<name>.png`. Phones and tablets share the
/// bottom-navigation layout, so one walkthrough covers every device.

/// Pumps frames for [ms] instead of pumpAndSettle, which never settles while
/// a spinner or streaming indicator is animating.
Future<void> _settle(WidgetTester tester, [int ms = 1500]) async {
  for (var waited = 0; waited < ms; waited += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await _settle(tester, 2000);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture store screenshots', (tester) async {
    // A fresh install: not paired and not in the demo.
    await (await SharedPreferences.getInstance()).clear();
    await HostEndpointService.defaultSecureStorage.deleteAll();

    await app.main();
    await _settle(tester, 4000);
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await _settle(tester);
    }

    expect(find.text('Pair with your Mac'), findsOneWidget);
    await binding.takeScreenshot('01_pairing');

    await tester.tap(find.byKey(const ValueKey('pairing-demo')));
    await _settle(tester, 3000);
    expect(find.text('Pair with your Mac'), findsNothing);

    // The demo restarts the app with new services, so fetch the store now.
    final store = getIt<WorkspaceStore>();
    store.selectedProjectId.value = DemoData.projectId;
    await store.openConversation(DemoData.conversationId);
    await _openTab(tester, 'Chat');
    await binding.takeScreenshot('02_chat');

    await _openTab(tester, 'Projects');
    await binding.takeScreenshot('03_projects');

    await _openTab(tester, 'Changes');
    await binding.takeScreenshot('04_changes');

    await store.selectChangedFile('lib/ui/hourly_forecast_strip.dart');
    await _openTab(tester, 'Diff');
    await binding.takeScreenshot('05_diff');
  });
}
