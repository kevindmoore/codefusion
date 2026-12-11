import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/terminals/terminal_panel.dart';
import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

/// Records what the terminal sends to the Host.
class _KeysHost extends HostClient {
  _KeysHost() : super(Uri.parse('ws://127.0.0.1:1/ws'));

  final typed = StringBuffer();

  @override
  bool get isConnected => true;

  @override
  Future<Map<String, Object?>> request(
    String method, [
    Map<String, Object?> payload = const {},
  ]) async {
    if (method == HostMethods.terminalInput) {
      typed.write(payload['data']);
    }
    return const {};
  }
}

void main() {
  // Flutter on Windows refuses xterm's text-input client, so there the view
  // must read keys itself; typing has to reach the Host either way.
  for (final platform in [TargetPlatform.windows, TargetPlatform.macOS]) {
    testWidgets('typing reaches the shell on ${platform.name}', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      try {
        final host = _KeysHost();
        final store = WorkspaceStore(host);
        final now = DateTime.now().toUtc();
        store.projects.value = [
          Project(
            id: 'p1',
            name: 'Demo',
            rootPath: '/tmp/demo',
            createdAt: now,
            updatedAt: now,
          ),
        ];
        store.selectedProjectId.value = 'p1';
        store.isConnected.value = true;
        store.terminals.sessions.value = [
          const TerminalInfo(
            id: 't1',
            projectId: 'p1',
            workingDirectory: '/tmp/demo',
          ),
        ];
        store.terminals.selectedId.value = 't1';
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: TerminalPanel(store: store)),
          ),
        );
        await tester.pump();
        final view = tester.widget<TerminalView>(find.byType(TerminalView));
        expect(view.hardwareKeyboardOnly, platform == TargetPlatform.windows);

        await tester.tap(find.byType(TerminalView));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        if (platform == TargetPlatform.windows) {
          expect(host.typed.toString(), 'ls\r');
        } else {
          // Elsewhere letters come through the text-input client; Enter is
          // a key either way.
          expect(host.typed.toString(), endsWith('\r'));
        }
        // Let the tap's double-tap timer run out.
        await tester.pump(const Duration(seconds: 1));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
}
