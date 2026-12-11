import 'dart:io';

import 'package:codefusion_host/src/host_path_policy.dart';
import 'package:codefusion_host/src/module_registry.dart';
import 'package:codefusion_host/src/process_engine.dart';
import 'package:codefusion_host/src/runners/host_runner_handler.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';

import 'support/fake_tool.dart';

void main() {
  late CodeFusionDatabase db;
  late Directory dir;
  late ProcessEngine engine;
  late HostRunnerHandler handler;

  setUp(() async {
    db = CodeFusionDatabase(NativeDatabase.memory());
    dir = Directory.systemTemp.createTempSync('cf_runner_dir_');
    Directory('${dir.path}/app').createSync();
    final now = DateTime.now().toUtc();
    await db.upsertProject(
      Project(
        id: 'p',
        name: 'p',
        rootPath: dir.path,
        createdAt: now,
        updatedAt: now,
      ),
    );
    engine = ProcessEngine();
    handler = HostRunnerHandler(
      db: db,
      processEngine: engine,
      moduleRegistry: ModuleRegistry(),
      pathPolicy: HostPathPolicy(rootsProvider: () async => [dir.path]),
    );
  });
  tearDown(() async {
    await engine.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Map<String, Object?> start(String? workingDirectory) => {
    'runner': RunnerConfig(
      id: 'r',
      projectId: 'p',
      name: 'r',
      executable: FakeTool.write(
        dir,
        'echo_args',
        sh: r'echo "$@"',
        cmd: 'echo %*',
      ),
      arguments: const ['hi'],
      workingDirectory: workingDirectory,
    ).toJson(),
  };

  test('a working directory outside the projects is refused', () async {
    for (final wd in ['/etc', '${dir.path}/../', '/tmp/../etc']) {
      await expectLater(
        handler.handle(HostMethods.runnerStart, start(wd)),
        throwsA(anything),
        reason: wd,
      );
    }
  });

  test('a folder inside the project (absolute or relative) runs', () async {
    final abs = await handler.handle(
      HostMethods.runnerStart,
      start('${dir.path}/app'),
    );
    expect(abs['pid'], isA<int>());
    final rel = await handler.handle(HostMethods.runnerStart, start('app'));
    expect(rel['pid'], isA<int>());
  });
}
