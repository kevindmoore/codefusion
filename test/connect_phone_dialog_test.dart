import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/connect_phone_dialog.dart';
import 'package:codefusion/services/connect_link.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

const _key = 'BwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwcHBwc';

/// Answers the phone-access requests the dialog makes, like a Host would.
class _FakeHost extends HostClient {
  _FakeHost() : super(Uri.parse('ws://127.0.0.1:7420'), accessToken: 'tok');

  bool lan = false;
  bool tunnel = false;
  String? relay;
  final configureCalls = <Map<String, Object?>>[];

  Map<String, Object?> get _info => {
    'publicKey': _key,
    'hostId': 'abcdefghijklmnopqrstuv',
    'lanEnabled': lan,
    'lanPort': 7421,
    'lanListening': lan,
    'lanAddresses': lan ? ['192.168.1.20'] : <String>[],
    'tunnelEnabled': tunnel,
    'tunnelStatus': tunnel ? 'connected' : 'off',
    if (tunnel) 'tunnelUrl': 'wss://quiet-wolf-demo.trycloudflare.com',
    'relayUrl': ?relay,
    'relayStatus': relay == null ? 'off' : 'connected',
    if (relay != null)
      'phoneRelayUrl':
          'wss://relay.example.com/v1/client?id=abcdefghijklmnopqrstuv',
  };

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async {
    if (method == HostMethods.remoteConfigure) {
      configureCalls.add(payload);
      if (payload.containsKey('lanEnabled')) {
        lan = payload['lanEnabled'] == true;
      }
      if (payload.containsKey('tunnelEnabled')) {
        tunnel = payload['tunnelEnabled'] == true;
      }
      if (payload.containsKey('relayUrl')) {
        final r = payload['relayUrl'] as String;
        relay = r.isEmpty ? null : r;
      }
    }
    return _info;
  }
}

Future<void> _open(WidgetTester tester, WorkspaceStore store) async {
  // Tall enough that the whole dialog is on screen without scrolling.
  tester.view.physicalSize = const Size(1000, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showConnectPhoneDialog(context, store),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

ConnectLink _scanned(WidgetTester tester) {
  final qr = tester.widget<QrImageView>(find.byType(QrImageView));
  return ConnectLink.tryParse((qr.key! as ValueKey<String>).value)!;
}

void main() {
  testWidgets('same Wi-Fi and relay give one encrypted QR code', (
    tester,
  ) async {
    final host = _FakeHost();
    await _open(tester, WorkspaceStore(host));
    expect(find.byType(QrImageView), findsNothing);

    await tester.tap(find.byKey(const ValueKey('connect-phone-lan')));
    await tester.pumpAndSettle();
    expect(host.configureCalls.single, {'lanEnabled': true});
    var link = _scanned(tester);
    expect(link.uri.toString(), 'ws://192.168.1.20:7421');
    expect(link.hostKey, _key);
    expect(link.token, 'tok');
    expect(link.alternates, isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('connect-phone-relay')),
      'https://relay.example.com',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    link = _scanned(tester);
    expect(link.uri.toString(), 'ws://192.168.1.20:7421');
    expect(
      link.alternates.single.toString(),
      'wss://relay.example.com/v1/client?id=abcdefghijklmnopqrstuv',
    );
    expect(find.textContaining('Connected to the relay'), findsOneWidget);

    // Closing the dialog cancels its status polling.
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });

  testWidgets('the Cloudflare tunnel switch adds its address to the QR', (
    tester,
  ) async {
    final host = _FakeHost();
    await _open(tester, WorkspaceStore(host));

    await tester.tap(find.byKey(const ValueKey('connect-phone-tunnel')));
    await tester.pumpAndSettle();
    expect(host.configureCalls.single, {'tunnelEnabled': true});
    var link = _scanned(tester);
    expect(link.uri.toString(), 'wss://quiet-wolf-demo.trycloudflare.com');
    expect(link.hostKey, _key);
    expect(link.alternates, isEmpty);
    expect(
      find.textContaining('Connected: quiet-wolf-demo.trycloudflare.com'),
      findsOneWidget,
    );

    // With Wi-Fi on, the phone tries the Wi-Fi address first.
    await tester.tap(find.byKey(const ValueKey('connect-phone-lan')));
    await tester.pumpAndSettle();
    link = _scanned(tester);
    expect(link.uri.toString(), 'ws://192.168.1.20:7421');
    expect(link.alternates.single.host, 'quiet-wolf-demo.trycloudflare.com');

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });

  testWidgets('an own tunnel address gives a plain wss QR code', (
    tester,
  ) async {
    final store = WorkspaceStore(_FakeHost());
    await _open(tester, store);
    await tester.tap(find.byKey(const ValueKey('connect-phone-custom-toggle')));
    await tester.pumpAndSettle();

    final field = find.byKey(const ValueKey('connect-phone-custom'));
    // This Mac's own address can't be reached from a phone.
    await tester.enterText(field, 'ws://127.0.0.1:7420');
    await tester.pump();
    expect(find.byType(QrImageView), findsNothing);

    await tester.enterText(field, 'https://codefusion.example.com');
    await tester.pump();
    final link = _scanned(tester);
    expect(link.uri.toString(), 'wss://codefusion.example.com');
    expect(link.token, 'tok');
    expect(link.hostKey, isNull);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });
}
