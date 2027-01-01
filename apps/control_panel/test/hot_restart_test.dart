import 'dart:io';

import 'package:codefusion_control/control_script.dart';
import 'package:codefusion_control/dart_control_runner.dart';
import 'package:codefusion_control/hot_restarter.dart';
import 'package:codefusion_control/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final button = find.byKey(const ValueKey('action-appHotRestart'));

  Future<List<String>> pump(WidgetTester tester, String status) async {
    // The smallest the window gets.
    tester.view.physicalSize = const Size(400, 360);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final commands = <String>[];
    final controller = ControlPanelController((command) async {
      if (command == 'status') return (exitCode: 0, output: status);
      commands.add(command);
      return (exitCode: 0, output: 'Hot restarted the app.');
    });
    await tester.pumpWidget(ControlPanelApp(controller: controller));
    await controller.refresh();
    await tester.pump();
    expect(tester.takeException(), isNull);
    return commands;
  }

  testWidgets('Hot Restart runs straight away when the app is ready', (
    tester,
  ) async {
    final commands = await pump(tester, 'server=up app=up\nhot=yes');
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(commands, ['app-hot-restart']);
    expect(find.text('Hot restarted the app.'), findsOneWidget);
  });

  testWidgets('Hot Restart is off until ready, and hidden if unsupported', (
    tester,
  ) async {
    await pump(tester, 'server=up app=up\nhot=no');
    expect(tester.widget<ButtonStyleButton>(button).onPressed, isNull);
    await pump(tester, 'server=up app=up');
    expect(button, findsNothing);
  });

  test('a compile error is not reported as a restart', () {
    expect(HotRestarter.resultIn('Performing hot restart...      \n'), isNull);
    expect(
      HotRestarter.resultIn('Restarted application in 1,274ms.\n')!.exitCode,
      0,
    );
    final broken = HotRestarter.resultIn(
      'Performing hot restart...      \n'
      "lib/main.dart:123:9: Error: A value of type 'String' can't be "
      'assigned.\nint x = "no";\n        ^\n'
      'Restarted application in 51ms.\n',
    )!;
    expect(broken.exitCode, 1);
    expect(broken.output, contains('lib/main.dart:123:9: Error:'));
  });

  test('the panel hot restarts the flutter run it started', () async {
    final home = await Directory.systemTemp.createTemp('cf hot ');
    addTearDown(() => home.delete(recursive: true));
    final bin = Directory('${home.path}/bin')..createSync();
    final flutter = File('${bin.path}/flutter')
      // Called as: run -d <device> --pid-file <file>
      ..writeAsStringSync(r'''
#!/bin/sh
trap 'echo "Restarted application in 5ms."' USR2
trap 'rm -f "$5"; exit 0' TERM
echo $$ > "$5"
while :; do sleep 0.1; done
''');
    Process.runSync('chmod', ['+x', flutter.path]);
    var running = false;
    final runner = DartControlRunner(
      home.path,
      homeDir: home.path,
      environment: {
        'PATH': '${bin.path}:/usr/bin:/bin',
        'CODEFUSION_HOST_PORT': '1',
      },
      isAppRunning: () async => running,
    );
    final pidFile = File('${home.path}/.codefusion/app_hot_restart.pid')
      ..createSync(recursive: true)
      // Left over, and now some other program's (this test's) pid: it must
      // not be signalled, which would end it.
      ..writeAsStringSync('$pid');
    expect((await runner('app-hot-restart')).exitCode, 1);

    expect((await runner('app-start')).exitCode, 0);
    running = true;
    var ready = false;
    for (var i = 0; i < 50 && !ready; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      ready = (await runner('status')).output.contains('hot=yes');
    }
    expect(ready, isTrue);
    final started = int.parse(pidFile.readAsStringSync().trim());
    addTearDown(() => Process.killPid(started, ProcessSignal.sigkill));

    for (var i = 0; i < 2; i++) {
      final r = await runner('app-hot-restart');
      expect(r, (exitCode: 0, output: 'Hot restarted the app.'));
    }
    expect(pidFile.readAsStringSync().trim(), '$started');

    Process.killPid(started);
    for (var i = 0; i < 50 && pidFile.existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect((await runner('status')).output, contains('hot=no'));
  }, skip: Platform.isWindows ? 'Windows has no SIGUSR2' : false);
}
