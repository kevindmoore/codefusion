import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/host_service.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';

import 'support/fake_tool.dart';

void main() {
  late CodeFusionDatabase db;
  late CodeFusionHostService host;
  late HostClient client;
  late Directory dir;
  late Project project;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('cf_runner_host_');
    db = CodeFusionDatabase(NativeDatabase.memory());
    host = CodeFusionHostService(db: db);
    await host.start();
    client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
    await client.connect();
    project = await client.addProject(dir.path, name: 'Runners');
  });

  tearDown(() async {
    await client.dispose();
    await host.stop();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  RunnerConfig sleeper() => RunnerConfig(
    id: 'r-sleep',
    projectId: project.id,
    name: 'Sleeper',
    executable: FakeTool.write(
      dir,
      'sleeper',
      sh: 'exec sleep 30',
      cmd: FakeTool.cmdSleep(30),
    ),
  );

  Future<ProcessStatus> statusOf(String id) async {
    for (var i = 0; i < 100; i++) {
      final s = (await client.runnerStatuses())[id];
      if (s != null) return s;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    fail('no status for $id');
  }

  test('statuses survive a reconnect and delete stops the runner', () async {
    await client.saveRunner(sleeper());
    await client.startRunner(sleeper());
    expect(await statusOf('r-sleep'), ProcessStatus.running);

    // A client that connects later still learns it is running.
    final late = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
    await late.connect();
    addTearDown(late.dispose);
    expect((await late.runnerStatuses())['r-sleep'], ProcessStatus.running);

    await client.deleteRunner('r-sleep');
    expect(await client.listRunners(project.id), isEmpty);
    expect(await client.runnerStatuses(), isNot(contains('r-sleep')));
  });

  test('a reload on a runner that is not running says so', () async {
    final result = await client.executeRunnerAction('nope', 'hotReload');
    expect(result.ok, isFalse);
    expect(result.message, 'The runner is not running.');
  });

  test('analyze runs for a stopped runner when its config is sent', () async {
    // A stand-in `flutter` that only answers `analyze`.
    final flutter = FakeTool.write(
      dir,
      'flutter',
      sh: r'echo "No issues found! ($1)"',
      cmd: 'echo No issues found! (%~1)',
    );
    final runner = RunnerConfig(
      id: 'r-app',
      projectId: project.id,
      name: 'App',
      executable: flutter,
      arguments: const ['run', '--machine'],
      moduleId: 'flutter',
    );
    final lines = <String>[];
    final done = Completer<String>();
    final sub = client.events.listen((env) {
      if (env.method == HostMethods.eventRunnerLog &&
          env.payload['processId'] == 'r-app:analyze') {
        lines.add(env.payload['line'] as String);
      }
      if (env.method == HostMethods.eventRunnerStatus &&
          env.payload['runnerId'] == 'r-app:analyze' &&
          env.payload['status'] != 'running' &&
          !done.isCompleted) {
        done.complete(env.payload['status'] as String);
      }
    });
    addTearDown(sub.cancel);

    final result = await client.executeRunnerAction(
      'r-app',
      'analyze',
      runner: runner,
    );
    expect(result.ok, isTrue);
    expect(await done.future.timeout(const Duration(seconds: 10)), 'completed');
    // It ran in the project folder, since the runner named none.
    expect(lines, contains('Running flutter analyze in ${dir.path}'));
    expect(lines, contains('No issues found! (analyze)'));
  });

  test('analyze is refused for a runner that is not Flutter', () async {
    final result = await client.executeRunnerAction(
      'r-sleep',
      'analyze',
      runner: sleeper(),
    );
    expect(result.ok, isFalse);
    expect(result.message, 'analyze is not available for this runner.');
  });
}
