import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/process_engine.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

import 'support/fake_tool.dart';

void main() {
  // macOS/Linux: SIGUSR1/SIGUSR2 plus the `r`/`R` keystroke; Windows has no
  // such signals, so there the keystroke alone has to do it.
  test('executeAction sends SIGUSR1/SIGUSR2 and flushes stdin', () async {
    final tempDir = Directory.systemTemp.createTempSync('cf_proc_test_');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final script = File('${tempDir.path}/target.dart');
    script.writeAsStringSync(r'''
import 'dart:convert';
import 'dart:io';
void main() async {
  if (!Platform.isWindows) {
    ProcessSignal.sigusr1.watch().listen((_) => stdout.writeln('GOT_USR1'));
    ProcessSignal.sigusr2.watch().listen((_) => stdout.writeln('GOT_USR2'));
  }
  stdin.transform(utf8.decoder).transform(const LineSplitter()).listen((l) {
    if (l.trim() == 'r') stdout.writeln('GOT_USR1');
    if (l.trim() == 'R') stdout.writeln('GOT_USR2');
  });
  stdout.writeln('READY');
  await Future<void>.delayed(const Duration(seconds: 10));
  exit(0);
}
''');

    final engine = ProcessEngine();
    addTearDown(engine.dispose);

    final seenLogs = <String>[];
    final ready = Completer<void>();
    final gotUsr1 = Completer<void>();
    final gotUsr2 = Completer<void>();
    final sub = engine.logs.listen((event) {
      seenLogs.add(event.line);
      if (event.line == 'READY' && !ready.isCompleted) ready.complete();
      if (event.line == 'GOT_USR1' && !gotUsr1.isCompleted) gotUsr1.complete();
      if (event.line == 'GOT_USR2' && !gotUsr2.isCompleted) gotUsr2.complete();
    });
    addTearDown(sub.cancel);

    final handle = await engine.start(
      RunnerConfig(
        id: 'runner-1',
        projectId: 'proj-1',
        name: 'Test Runner',
        executable: Platform.resolvedExecutable,
        arguments: [script.path],
        workingDirectory: tempDir.path,
        moduleId: 'flutter',
      ),
    );
    // Attach pidFilePath via a second handle or verify direct kill fallback;
    // since executable is Dart here, fallback _process.kill(signal) delivers
    // SIGUSR1/SIGUSR2 directly to the process.
    expect(handle.status, ProcessStatus.running);
    await ready.future.timeout(const Duration(seconds: 5));

    expect((await engine.executeAction('runner-1', 'hotReload')).ok, isTrue);
    await gotUsr1.future.timeout(const Duration(seconds: 5));

    expect((await engine.executeAction('runner-1', 'hotRestart')).ok, isTrue);
    await gotUsr2.future.timeout(const Duration(seconds: 5));

    expect(seenLogs, containsAll(['READY', 'GOT_USR1', 'GOT_USR2']));
  });

  group('Flutter machine mode', () {
    late Directory dir;
    late String flutter;
    late ProcessEngine engine;
    late List<ProcessLogEvent> logs;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('cf_fake_flutter_');
      // A stand-in for the Flutter tool that speaks its machine protocol.
      File('${dir.path}/fake_flutter.dart').writeAsStringSync(r'''
import 'dart:convert';
import 'dart:io';
void main(List<String> args) async {
  if (args.first == 'analyze') { stdout.writeln('No issues found!'); exit(0); }
  if (args.first == 'test') { stderr.writeln('1 test failed'); exit(1); }
  void send(Object m) => stdout.writeln(jsonEncode([m]));
  send({'event': 'daemon.connected', 'params': {'pid': pid}});
  send({'event': 'app.start', 'params': {'appId': 'a1', 'deviceId': 'fake'}});
  send({'event': 'app.started', 'params': {'appId': 'a1'}});
  await for (final line in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    final req = (jsonDecode(line) as List).single as Map;
    if (req['method'] == 'app.restart') {
      send({'id': req['id'], 'result': {'code': 0, 'message': ''}});
      final full = (req['params'] as Map)['fullRestart'] == true;
      send({'event': 'app.log', 'params': {'appId': 'a1', 'log': full ? 'RESTARTED' : 'RELOADED'}});
    } else if (req['method'] == 'app.stop') {
      send({'id': req['id'], 'result': true});
      send({'event': 'app.stop', 'params': {'appId': 'a1'}});
      exit(0);
    }
  }
}
''');
      flutter = FakeTool.dart(dir, 'flutter', '${dir.path}/fake_flutter.dart');
      engine = ProcessEngine();
      logs = [];
      engine.logs.listen(logs.add);
    });

    tearDown(() async {
      await engine.dispose();
      dir.deleteSync(recursive: true);
    });

    RunnerConfig runner() => RunnerConfig(
      id: 'r1',
      projectId: 'p1',
      name: 'App',
      executable: flutter,
      arguments: const ['run', '--machine', '-d', 'fake'],
      workingDirectory: dir.path,
      moduleId: 'flutter',
    );

    Future<ProcessStatus> finished(String id) => engine.statusChanges
        .firstWhere((s) => s.$1 == id && s.$2 != ProcessStatus.running)
        .then((s) => s.$2)
        .timeout(const Duration(seconds: 20));

    Future<void> logged(String text) async {
      for (var i = 0; i < 200; i++) {
        if (logs.any((l) => l.line == text)) return;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      fail('never logged "$text"; got ${logs.map((l) => l.line).toList()}');
    }

    test('reload goes through the tool and stop asks it to quit', () async {
      await engine.start(runner());
      await logged('App started. Hot reload is ready.');

      final reload = await engine.executeAction('r1', 'hotReload');
      expect(reload.ok, isTrue);
      expect(reload.message, startsWith('Hot reload done in'));
      await logged('RELOADED');

      final stopped = finished('r1');
      await engine.stop('r1');
      expect(await stopped, ProcessStatus.cancelled);
      await logged('App stopped.');
      expect(logs.where((l) => l.line.startsWith('[{')), isEmpty);
    });

    test('analyze and test run as tasks with their own status', () async {
      final analyzed = finished('r1:analyze');
      await engine.runTask(runner(), 'analyze');
      expect(await analyzed, ProcessStatus.completed);
      await logged('flutter analyze finished with no problems.');
      expect(
        logs.where((l) => l.processId == 'r1:analyze').map((l) => l.line),
        contains('No issues found!'),
      );

      final tested = finished('r1:test');
      await engine.runTask(runner(), 'test');
      expect(await tested, ProcessStatus.failed);
      await logged('flutter test finished with exit code 1.');
    });

    test('a missing executable fails with a reason in the log', () async {
      final failed = finished('r1');
      await expectLater(
        engine.start(runner().copyWith(executable: '${dir.path}/nope')),
        throwsA(isA<ProcessException>()),
      );
      expect(await failed, ProcessStatus.failed);
      expect(logs.single.line, startsWith('Could not start'));
    });
  });
}
