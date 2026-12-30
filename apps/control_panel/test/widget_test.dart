import 'dart:async';
import 'dart:io';

import 'package:codefusion_control/control_script.dart';
import 'package:codefusion_control/dart_control_runner.dart';
import 'package:codefusion_control/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Stands in for codefusion_ctl.sh: records commands, never starts or stops
/// anything.
class FakeScript {
  final commands = <String>[];
  var server = 'up';
  var app = 'down';
  Completer<void>? gate;
  var failNext = false;

  Future<ScriptResult> call(String command) async {
    if (command == 'status') {
      return (exitCode: 0, output: 'server=$server app=$app');
    }
    commands.add(command);
    await gate?.future;
    if (failNext) {
      failNext = false;
      return (
        exitCode: 1,
        output: 'Starting the Host...\nThe Host did not start.',
      );
    }
    switch (command) {
      case 'start':
      case 'restart':
        server = 'up';
        app = 'up';
      case 'stop':
        server = 'down';
        app = 'down';
      case 'server-start':
      case 'server-restart':
        server = 'up';
      case 'server-stop':
        server = 'down';
      case 'app-start':
      case 'app-restart':
        app = 'up';
      case 'app-stop':
        app = 'down';
    }
    return (exitCode: 0, output: 'Working...\nDone: $command');
  }
}

void main() {
  late FakeScript script;
  late ControlPanelController controller;

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(420, 390),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    controller = ControlPanelController(script.call);
    await tester.pumpWidget(ControlPanelApp(controller: controller));
    await controller.refresh();
    await tester.pump();
  }

  setUp(() => script = FakeScript());

  testWidgets(
    'shows separate Server and App cards without overflow at min size',
    (tester) async {
      await pump(tester, size: const Size(400, 360));
      expect(find.text('Server (Host)'), findsOneWidget);
      expect(find.text('Desktop App'), findsOneWidget);
      expect(find.text('Running'), findsOneWidget);
      expect(find.text('Stopped'), findsOneWidget);
      expect(find.text('Start All'), findsOneWidget);
      expect(find.text('Restart All'), findsOneWidget);
      expect(find.text('Stop All'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('enables only valid actions for each service state', (
    tester,
  ) async {
    await pump(tester);

    ButtonStyleButton buttonFor(ControlAction action) =>
        tester.widget<ButtonStyleButton>(
          find.byKey(ValueKey('action-${action.name}')),
        );

    // Server is up, App is down.
    expect(buttonFor(ControlAction.serverStart).onPressed, isNull);
    expect(buttonFor(ControlAction.serverRestart).onPressed, isNotNull);
    expect(buttonFor(ControlAction.serverStop).onPressed, isNotNull);
    expect(buttonFor(ControlAction.appStart).onPressed, isNotNull);
    expect(buttonFor(ControlAction.appRestart).onPressed, isNull);
    expect(buttonFor(ControlAction.appStop).onPressed, isNull);
    expect(buttonFor(ControlAction.startAll).onPressed, isNotNull);
    expect(buttonFor(ControlAction.restartAll).onPressed, isNotNull);
    expect(buttonFor(ControlAction.stopAll).onPressed, isNotNull);

    // Start the app -> both running -> Start All becomes disabled.
    await tester.tap(find.byKey(const ValueKey('action-appStart')));
    await tester.pumpAndSettle();
    expect(buttonFor(ControlAction.startAll).onPressed, isNull);
    expect(buttonFor(ControlAction.restartAll).onPressed, isNotNull);
    expect(buttonFor(ControlAction.stopAll).onPressed, isNotNull);
  });

  testWidgets('app start, restart, and stop run straight away', (tester) async {
    await pump(tester);

    await tester.tap(find.byKey(const ValueKey('action-appStart')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('action-appRestart')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('action-appStop')));
    await tester.pumpAndSettle();

    expect(script.commands, ['app-start', 'app-restart', 'app-stop']);
    expect(find.text('Done: app-stop'), findsOneWidget);
  });

  testWidgets(
    'server stop, server restart, and stop all ask first while Host is up',
    (tester) async {
      await pump(tester);

      await tester.tap(find.byKey(const ValueKey('action-serverRestart')));
      await tester.pumpAndSettle();
      expect(find.textContaining('agent that is working'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(script.commands, isEmpty);

      await tester.tap(find.byKey(const ValueKey('action-serverStop')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Stop Server'));
      await tester.pumpAndSettle();
      expect(script.commands, ['server-stop']);
      expect(find.text('Stopped'), findsNWidgets(2));

      // Starting the server when down needs no confirmation.
      await tester.tap(find.byKey(const ValueKey('action-serverStart')));
      await tester.pumpAndSettle();
      expect(script.commands, ['server-stop', 'server-start']);

      // Stop All asks while Host is up.
      await tester.tap(find.byKey(const ValueKey('action-stopAll')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Stop All'));
      await tester.pumpAndSettle();
      expect(script.commands, ['server-stop', 'server-start', 'stop']);
    },
  );

  testWidgets('buttons are disabled while an action runs', (tester) async {
    await pump(tester);
    script.gate = Completer<void>();
    await tester.tap(find.byKey(const ValueKey('action-appStart')));
    await tester.pump();
    expect(find.text('Starting the app…'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('action-startAll')));
    await tester.pump();
    expect(script.commands, [
      'app-start',
    ], reason: 'Start All was ignored while busy');
    script.gate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('app Start, Restart, and Stop stay disabled while starting', (
    tester,
  ) async {
    script.app = 'starting';
    await pump(tester);

    ButtonStyleButton buttonFor(ControlAction action) =>
        tester.widget<ButtonStyleButton>(
          find.byKey(ValueKey('action-${action.name}')),
        );

    expect(find.text('Starting…'), findsOneWidget);
    expect(buttonFor(ControlAction.appStart).onPressed, isNull);
    expect(buttonFor(ControlAction.appRestart).onPressed, isNull);
    expect(buttonFor(ControlAction.appStop).onPressed, isNull);
    expect(buttonFor(ControlAction.startAll).onPressed, isNull);
    expect(buttonFor(ControlAction.restartAll).onPressed, isNull);
  });

  testWidgets('Restart All asks first while Host is up, then runs restart', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('action-restartAll')));
    await tester.pumpAndSettle();
    expect(find.textContaining('agent that is working'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Restart All'));
    await tester.pumpAndSettle();
    expect(script.commands, ['restart']);
    expect(find.text('Running'), findsNWidgets(2));
  });

  testWidgets('a failure shows the script\'s last line', (tester) async {
    await pump(tester);
    script.failNext = true;
    await tester.tap(find.byKey(const ValueKey('action-startAll')));
    await tester.pumpAndSettle();
    expect(find.text('The Host did not start.'), findsOneWidget);
    expect(controller.failed, isTrue);
  });

  test('finds the checkout from a path inside it', () {
    final root = Directory.systemTemp.createTempSync('cf-root');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/services/host/bin/codefusion_host.dart')
        .createSync(recursive: true);
    final inside = Directory(
      '${root.path}/apps/control_panel/build/x.app/Contents/MacOS',
    )..createSync(recursive: true);
    expect(
      findCheckout(environment: const {}, startPaths: [inside.path]),
      root.path,
    );
    expect(
      findCheckout(
        environment: const {},
        startPaths: [Directory.systemTemp.path],
      ),
      isNull,
    );
  });

  test('DartControlRunner parses .env files', () {
    final parsed = DartControlRunner.parseDotEnv('''
# Comment
CODEFUSION_HOST_PORT=7500
export CODEFUSION_VPS_HOST="user@example.com"
SINGLE='value'
''');
    expect(parsed, {
      'CODEFUSION_HOST_PORT': '7500',
      'CODEFUSION_VPS_HOST': 'user@example.com',
      'SINGLE': 'value',
    });
  });

  test('DartControlRunner rotates oversized logs', () {
    final dir = Directory.systemTemp.createTempSync('cf-log-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final log = File('${dir.path}/host.log')..writeAsStringSync('1234567890');
    DartControlRunner.rotateLogIfNeeded(log, maxBytes: 5);
    expect(log.existsSync(), isFalse);
    expect(File('${dir.path}/host.log.1').readAsStringSync(), '1234567890');
  });

  test('DartControlRunner checks Host /health over HTTP', () async {
    final prev = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = prev);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) {
      req.response.statusCode = req.uri.path == '/health' ? 200 : 404;
      req.response.close();
    });
    final port = server.port;
    expect(await DartControlRunner.checkHostHealth(port), isTrue);
    await server.close(force: true);
    expect(await DartControlRunner.checkHostHealth(port), isFalse);
  });

  test('the app pattern matches every CodeFusion build but not Control', () {
    final re = RegExp(DartControlRunner.macAppPattern);
    for (final path in [
      '/Applications/CodeFusion.app/Contents/MacOS/CodeFusion',
      '/x/codefusion/build/macos/Build/Products/Debug/'
          'CodeFusion.app/Contents/MacOS/CodeFusion',
      '/x/codefusion/build/macos/Build/Products/Release/'
          'CodeFusion.app/Contents/MacOS/CodeFusion',
    ]) {
      expect(re.hasMatch(path), isTrue, reason: path);
    }
    expect(
      re.hasMatch(
        '/x/CodeFusion Control.app/Contents/MacOS/CodeFusion Control',
      ),
      isFalse,
    );
  });

  test('a failed app start reports what flutter run printed', () async {
    final home = await Directory.systemTemp.createTemp('cf panel & ');
    addTearDown(() => home.delete(recursive: true));
    final sep = Platform.pathSeparator;
    final bin = Directory('${home.path}${sep}bin')..createSync();
    if (Platform.isWindows) {
      File('${bin.path}\\flutter.bat').writeAsStringSync(
        '@echo off\r\necho Launching %*\r\n'
        'cmd.exe /d /c "echo main.cpp: error C1083: no such file" 1>&2\r\nexit /b 1\r\n',
      );
    } else {
      final script = File('${bin.path}/flutter')
        ..writeAsStringSync(
          '#!/bin/sh\necho "Launching \$@"\n'
          'echo "main.cpp: error C1083: no such file" >&2\nexit 1\n',
        );
      Process.runSync('chmod', ['+x', script.path]);
    }
    final path = Platform.environment.entries
        .firstWhere((e) => e.key.toUpperCase() == 'PATH')
        .value;
    final runner = DartControlRunner(
      home.path,
      homeDir: home.path,
      environment: {
        for (final e in Platform.environment.entries)
          if (e.key.toUpperCase() != 'PATH') e.key: e.value,
        'PATH': '${bin.path}${Platform.isWindows ? ';' : ':'}$path',
        'CODEFUSION_HOST_PORT': '1',
      },
      isAppRunning: () async => false,
    );
    expect((await runner('app-start')).exitCode, 0);
    final panel = ControlPanelController(runner.call);
    addTearDown(panel.dispose);
    for (var i = 0; i < 50 && !panel.failed; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await panel.refresh();
    }
    expect(panel.message, contains('error C1083: no such file'));
    expect(panel.message, contains('app.log'));
    expect(panel.appStarting, isFalse);
    final log = File('${home.path}$sep.codefusion${sep}app.log');
    expect(log.readAsStringSync(), contains('Launching run -d'));
  }, timeout: const Timeout(Duration(seconds: 40)));

  test('an app that started and was quit is not a failed start', () {
    expect(
      DartControlRunner.startErrorIn(
        'Built codefusion.exe\nFlutter run key commands.\nError: later\n',
      ),
      isNull,
    );
    expect(
      DartControlRunner.startErrorIn('Launching\nBuild process failed.\n'),
      'Build process failed.',
    );
    expect(DartControlRunner.startErrorIn(''), isNotNull);
  });

  test('status forgets an app pid file whose process is gone', () async {
    final home = await Directory.systemTemp.createTemp('cf_panel_');
    addTearDown(() => home.delete(recursive: true));
    final pidFile = File('${home.path}/.codefusion/app_flutter_run.pid')
      ..createSync(recursive: true)
      // A pid with no process (macOS pids stay below 99999).
      ..writeAsStringSync('99999\n');
    final runner = DartControlRunner(
      home.path,
      homeDir: home.path,
      environment: const {'CODEFUSION_HOST_PORT': '1'},
    );
    final r = await runner('status');
    // A CodeFusion app open on this machine reads as up; never "starting".
    expect(r.output, isNot(contains('app=starting')));
    if (r.output.contains('app=down')) expect(pidFile.existsSync(), isFalse);
  });
}
