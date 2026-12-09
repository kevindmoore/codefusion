import 'dart:io';

import 'package:codefusion_host/src/external_tool_service.dart';
import 'package:codefusion_host/src/git_engine.dart';
import 'package:codefusion_host/src/host_git_handler.dart';
import 'package:codefusion_host/src/host_path_policy.dart';
import 'package:core/core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;
  late Directory outside;
  late HostGitHandler handler;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('cf_policy_root_');
    outside = await Directory.systemTemp.createTemp('cf_policy_out_');
    await File('${root.path}/a.dart').writeAsString('ok\n');
    await File('${outside.path}/secret.txt').writeAsString('secret\n');
    handler = HostGitHandler(
      gitEngine: GitEngine(),
      pathPolicy: HostPathPolicy(rootsProvider: () async => [root.path]),
    );
  });

  tearDown(() async {
    await root.delete(recursive: true);
    await outside.delete(recursive: true);
  });

  test('fs.read and fs.list work inside a registered project', () async {
    final read = await handler.handle(HostMethods.fsRead, {
      'filePath': '${root.path}/a.dart',
    });
    expect(read['lines'], ['ok']);
    final list = await handler.handle(HostMethods.fsList, {
      'dirPath': root.path,
    });
    expect((list['entries'] as List).length, 1);
  });

  test('fs.read refuses files outside registered projects', () async {
    expect(
      handler.handle(HostMethods.fsRead, {
        'filePath': '${outside.path}/secret.txt',
      }),
      throwsStateError,
    );
    expect(
      handler.handle(HostMethods.fsList, {'dirPath': outside.path}),
      throwsStateError,
    );
  });

  test('".." segments and symlinks cannot escape a project', () async {
    expect(
      handler.handle(HostMethods.fsRead, {
        'filePath': '${root.path}/../${p.basename(outside.path)}/secret.txt',
      }),
      throwsStateError,
    );

    await Link('${root.path}/escape').create(outside.path);
    expect(
      handler.handle(HostMethods.fsRead, {
        'filePath': '${root.path}/escape/secret.txt',
      }),
      throwsStateError,
    );
  });

  test('git revisions that look like options are rejected', () async {
    expect(
      handler.handle(HostMethods.gitGetChanges, {
        'executionDir': root.path,
        'baseSha': '--output=${outside.path}/pwned',
      }),
      throwsArgumentError,
    );
    expect(File('${outside.path}/pwned').existsSync(), isFalse);
  });

  test('project roots cannot be / or the home directory', () {
    expect(() => HostPathPolicy.requireProjectRoot('/'), throwsArgumentError);
    final home = Platform.environment['HOME'];
    if (home != null) {
      expect(
        () => HostPathPolicy.requireProjectRoot(home),
        throwsArgumentError,
      );
    }
    expect(HostPathPolicy.requireProjectRoot(root.path), root.path);
  });

  test('external.open only launches the known editors', () {
    expect(
      ExternalToolService().open(toolId: '/bin/sh', targetPath: root.path),
      throwsArgumentError,
    );
  });

  test('a picked application must be an installed .app bundle', () {
    final app = Directory('${root.path}/Editor.app')..createSync();
    expect(ExternalToolService.applicationPath('app:${app.path}'), app.path);
    for (final bad in [
      'app:/bin/sh', // not an app bundle
      'app:Editor.app', // not absolute
      'app:${root.path}/Missing.app', // not installed
      'app:${root.path}/x/../Editor.app', // not a plain path
      '/Applications/Editor.app', // no app: prefix
    ]) {
      expect(ExternalToolService.applicationPath(bad), isNull, reason: bad);
    }
    expect(
      ExternalToolService().open(toolId: 'app:/bin/sh', targetPath: root.path),
      throwsArgumentError,
    );
  });
}
