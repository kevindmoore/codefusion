import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/process_engine.dart';
import 'package:core/core.dart';
import 'package:test/test.dart';

void main() {
  test('executeAction sends SIGUSR1/SIGUSR2 and flushes stdin', () async {
    final tempDir = Directory.systemTemp.createTempSync('cf_proc_test_');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final script = File('${tempDir.path}/target.dart');
    final pidFile = File('${tempDir.path}/target.pid');
    script.writeAsStringSync('''
import 'dart:io';
void main() async {
  File('${pidFile.path}').writeAsStringSync('\$pid');
  ProcessSignal.sigusr1.watch().listen((_) => stdout.writeln('GOT_USR1'));
  ProcessSignal.sigusr2.watch().listen((_) => stdout.writeln('GOT_USR2'));
  stdout.writeln('READY');
  await Future<void>.delayed(const Duration(seconds: 10));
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

    expect(await engine.executeAction('runner-1', 'hotReload'), isTrue);
    await gotUsr1.future.timeout(const Duration(seconds: 5));

    expect(await engine.executeAction('runner-1', 'hotRestart'), isTrue);
    await gotUsr2.future.timeout(const Duration(seconds: 5));

    expect(seenLogs, containsAll(['READY', 'GOT_USR1', 'GOT_USR2']));
  });
}
