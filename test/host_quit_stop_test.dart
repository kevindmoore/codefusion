import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:codefusion/features/settings/host_settings_section.dart';
import 'package:codefusion/services/host_launch_state.dart';
import 'package:codefusion/services/host_launcher.dart';
import 'package:codefusion/services/host_service_channel.dart';
import 'package:codefusion/services/login_shell_path.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:host_client/host_client.dart';
import 'package:material_ui/material_ui.dart';

class _Native extends HostServiceChannel {
  @override
  Future<String> loginItemStatus() async => HostServiceChannel.unsupported;

  @override
  Future<void> setStopOnQuitPid(int? pid) async {}
}

void main() {
  /// A launcher whose Host (pid 100) exits when asked; [stuck] keeps the
  /// port taken so the stop fails.
  ({HostLauncher launcher, List<int> terminated}) fakeLauncher({
    bool stuck = false,
  }) {
    final alive = <int>{100};
    final terminated = <int>[];
    // Moves only when the launcher sleeps, so stop timeouts take no time.
    var now = DateTime(2026);
    final launcher = HostLauncher(
      hostUri: Uri.parse('ws://127.0.0.1:7499'),
      bundledHostPath: '/Apps/CodeFusion.app/bin/codefusion_host',
      loginShellPath: LoginShellPath(
        environment: const {'SHELL': '/bin/zsh', 'HOME': ''},
        runner: (_, _, _) async => (exitCode: 0, stdout: ''),
      ),
      healthCheck: (_) async => alive.isNotEmpty,
      listeningPids: (_) async => alive.toList(),
      terminate: (pid) {
        terminated.add(pid);
        if (!stuck) alive.remove(pid);
      },
      forceKill: (pid) {
        if (!stuck) alive.remove(pid);
      },
      processCommand: (pid) async => alive.contains(pid) ? 'host' : null,
      portInUse: (_, _) async => stuck || alive.isNotEmpty,
      clock: () => now,
      sleep: (d) async => now = now.add(d),
      native: _Native(),
      environment: const {'HOME': '/tmp'},
    );
    return (launcher: launcher, terminated: terminated);
  }

  Future<void> pump(
    WidgetTester tester,
    HostLauncher launcher,
    Future<void> Function() quit,
  ) async {
    final store = WorkspaceStore(HostClient(Uri.parse('ws://127.0.0.1:1/ws')));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: HostSettingsSection(
              store: store,
              launcher: launcher,
              quitApp: quit,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('Quit and Stop asks first, stops the Host, then quits', (
    tester,
  ) async {
    final fake = fakeLauncher();
    var quits = 0;
    await pump(tester, fake.launcher, () async => quits++);

    await tester.tap(find.byKey(const ValueKey('quit-stop-host')));
    await tester.pumpAndSettle();
    expect(find.text('Quit and stop the Host?'), findsOneWidget);
    expect(fake.terminated, isEmpty, reason: 'nothing before confirming');

    await tester.tap(find.byKey(const ValueKey('confirm-quit-stop-host')));
    await tester.pumpAndSettle();
    expect(fake.terminated, [100]);
    expect(fake.launcher.state.value, HostLaunchState.stopped);
    expect(quits, 1);
  });

  testWidgets('Cancel leaves the Host and the app running', (tester) async {
    final fake = fakeLauncher();
    var quits = 0;
    await pump(tester, fake.launcher, () async => quits++);

    await tester.tap(find.byKey(const ValueKey('quit-stop-host')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(fake.terminated, isEmpty);
    expect(quits, 0);
  });

  testWidgets('a Host that will not stop keeps the app open and says so', (
    tester,
  ) async {
    final fake = fakeLauncher(stuck: true);
    var quits = 0;
    await pump(tester, fake.launcher, () async => quits++);

    await tester.tap(find.byKey(const ValueKey('quit-stop-host')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-quit-stop-host')));
    await tester.pumpAndSettle();
    expect(quits, 0);
    expect(find.textContaining('still in use'), findsOneWidget);
  });
}
