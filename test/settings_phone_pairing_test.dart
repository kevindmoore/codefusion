import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/settings_panel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: SettingsPanel(
        store: WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws'))),
      ),
    ),
  ),
);

void main() {
  testWidgets('the Mac shows the phone QR code option', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await _pump(tester);
    expect(find.text('Connect phone'), findsOneWidget);
    expect(find.text('Show QR code'), findsOneWidget);
    expect(find.text('Change'), findsOneWidget);
    expect(find.text('Pair with your computer'), findsNothing);
    // The old pairing code the phone's scanner could not read is gone.
    expect(find.text('Mobile Remote Pairing'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a phone is told how to pair and shows no QR code', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await _pump(tester);
    expect(find.text('Pair with your computer'), findsOneWidget);
    expect(find.textContaining('Settings → Connect phone'), findsOneWidget);
    expect(find.text('Show QR code'), findsNothing);
    expect(find.text('Connect phone'), findsNothing);
    expect(find.text('Mobile Remote Pairing'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });
}
