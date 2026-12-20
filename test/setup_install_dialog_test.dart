import 'dart:async';

import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/setup_dialog.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

/// Answers `setup.install` after sending some installer output; then
/// reports the tool as ready.
class _InstallHost extends HostClient {
  _InstallHost({this.output = 'Downloading codex…\n'})
    : super(Uri.parse('ws://127.0.0.1:1/ws'));

  final String output;

  final _events = StreamController<HostEnvelope>.broadcast();
  final requests = <(String, Map<String, Object?>)>[];
  final finish = Completer<int>();
  var installed = false;

  @override
  Stream<HostEnvelope> get events => _events.stream;

  SetupItem codex() => SetupItem(
    id: 'codex',
    name: 'Codex',
    kind: SetupItemKind.provider,
    state: installed ? SetupItemState.ready : SetupItemState.missing,
    version: installed ? 'codex-cli 1.2.3' : null,
    docsUrl: 'https://example.com/codex',
    installCommand: installed ? null : 'irm https://example.com/i.ps1 | iex',
  );

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async {
    requests.add((method, payload));
    switch (method) {
      case HostMethods.setupInstall:
        _events.add(
          HostEnvelope(
            type: HostEnvelopeType.event,
            method: HostMethods.eventSetupInstallOutput,
            payload: {'id': 'codex', 'text': output},
          ),
        );
        final code = await finish.future;
        installed = code == 0;
        return {
          'exitCode': code,
          'cancelled': false,
          'item': codex().toJson(),
          'signIn': 'codex',
        };
      case HostMethods.setupInstallCancel:
        finish.complete(1);
        return {'cancelled': true};
      case HostMethods.setupStatus:
        return {
          'items': [codex().toJson()],
        };
    }
    return const {};
  }
}

Future<_InstallHost> _open(WidgetTester tester, [_InstallHost? given]) async {
  final host = given ?? _InstallHost();
  final store = WorkspaceStore(host);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showSetupDialog(
              context,
              store,
              initialItems: [
                host.codex(),
                // No command: only the install page.
                const SetupItem(
                  id: 'antigravity',
                  name: 'Antigravity',
                  kind: SetupItemKind.provider,
                  state: SetupItemState.missing,
                  docsUrl: 'https://example.com/agy',
                ),
              ],
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return host;
}

void main() {
  testWidgets('installs after showing the command, then checks again', (
    tester,
  ) async {
    final host = await _open(tester);
    expect(find.byKey(const ValueKey('setup-install-codex')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('setup-install-antigravity')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('setup-install-codex')));
    await tester.pumpAndSettle();
    expect(find.text('irm https://example.com/i.ps1 | iex'), findsOneWidget);
    expect(host.requests, isEmpty, reason: 'nothing runs before agreeing');

    await tester.tap(find.widgetWithText(FilledButton, 'Install').last);
    await tester.pump();
    await tester.pump();
    expect(find.text('Downloading codex…\n'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);

    host.finish.complete(0);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Codex is installed (codex-cli 1.2.3)'),
      findsOneWidget,
    );
    expect(find.textContaining('run `codex`'), findsOneWidget);

    await tester.tap(find.text('Close').last);
    await tester.pumpAndSettle();
    expect(host.requests.last.$1, HostMethods.setupStatus);
    expect(find.text('Ready'), findsOneWidget);
  });

  testWidgets('points to the taskbar when Windows asks for an administrator', (
    tester,
  ) async {
    const hint = ValueKey('setup-install-admin-hint');
    final host = await _open(
      tester,
      _InstallHost(
        output:
            'The installer will request to run as administrator. '
            'Expect a prompt.\n',
      ),
    );
    await tester.tap(find.byKey(const ValueKey('setup-install-codex')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Install').last);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(hint), findsOneWidget);
    expect(find.textContaining('taskbar'), findsOneWidget);

    host.finish.complete(0);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.byKey(hint), findsNothing, reason: 'gone once it finishes');
  });

  testWidgets('no administrator hint for ordinary output', (tester) async {
    await _open(tester);
    await tester.tap(find.byKey(const ValueKey('setup-install-codex')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Install').last);
    await tester.pump();
    await tester.pump();
    expect(
      find.byKey(const ValueKey('setup-install-admin-hint')),
      findsNothing,
    );
  });

  testWidgets('Stop cancels the running install', (tester) async {
    final host = await _open(tester);
    await tester.tap(find.byKey(const ValueKey('setup-install-codex')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Install').last);
    await tester.pump();
    await tester.tap(find.text('Stop'));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(
      host.requests.map((r) => r.$1),
      contains(HostMethods.setupInstallCancel),
    );
    expect(
      find.textContaining('The installer failed (exit 1)'),
      findsOneWidget,
    );
  });
}
