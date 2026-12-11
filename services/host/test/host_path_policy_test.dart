import 'dart:io';

import 'package:codefusion_host/src/external_tool_service.dart';
import 'package:codefusion_host/src/git_engine.dart';
import 'package:codefusion_host/src/host_git_handler.dart';
import 'package:codefusion_host/src/host_path_policy.dart';
import 'package:core/core.dart';
import 'package:core/io.dart';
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

  test('macOS: a picked application must be an installed .app bundle', () {
    final app = Directory('${root.path}/Editor.app')..createSync();
    final mac = PlatformEnv(environment: const {}, isWindows: false);
    String? check(String id) =>
        ExternalToolService.applicationPath(id, env: mac);
    expect(check('app:${app.path}'), app.path);
    for (final bad in [
      'app:/bin/sh', // not an app bundle
      'app:Editor.app', // not absolute
      'app:${root.path}/Missing.app', // not installed
      'app:${root.path}/x/../Editor.app', // not a plain path
      '/Applications/Editor.app', // no app: prefix
    ]) {
      expect(check(bad), isNull, reason: bad);
    }
    expect(
      ExternalToolService().open(toolId: 'app:/bin/sh', targetPath: root.path),
      throwsArgumentError,
    );
  }, testOn: '!windows');

  group('Windows: a picked application', () {
    late Directory programs;
    late PlatformEnv win;

    File exe(String relative) => File(p.join(programs.path, relative))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('');

    setUp(() {
      programs = Directory(p.join(root.path, 'Program Files'))..createSync();
      win = PlatformEnv(
        environment: {'ProgramFiles': programs.path},
        isWindows: true,
      );
    });

    String? check(String path) =>
        ExternalToolService.applicationPath('app:$path', env: win);

    test('is an installed .exe in Program Files', () {
      final zed = exe(r'Zed\zed.exe');
      expect(check(zed.path), zed.path);
      expect(check(p.join(programs.path, r'Zed\Missing.exe')), isNull);
      expect(check(p.join(programs.path, r'Zed\x\..\zed.exe')), isNull);
    });

    test('is not outside the install folders', () {
      final elsewhere = File(p.join(root.path, 'tools', 'zed.exe'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('');
      expect(check(elsewhere.path), isNull);
    });

    test('is never a shell or script interpreter', () {
      for (final name in [
        r'PowerShell\7\pwsh.exe',
        r'Git\bin\bash.exe',
        r'nodejs\node.exe',
        r'Python\python.exe',
      ]) {
        expect(check(exe(name).path), isNull, reason: name);
      }
    });

    test('is not a batch file', () {
      expect(check(exe(r'Zed\zed.cmd').path), isNull);
    });
  }, testOn: 'windows');

  test('an app opens the file through the platform command', () async {
    final app = Directory('${root.path}/Editor.app')..createSync();
    final started = <(String, List<String>)>[];
    final service = ExternalToolService(
      platform: PosixCommands(
        env: PlatformEnv(environment: const {}, isWindows: false),
        isMacOS: true,
      ),
      start: (exe, args, _) async => started.add((exe, args)),
    );
    await service.open(toolId: 'app:${app.path}', targetPath: '/p/a.dart');
    expect(started.single.$1, '/usr/bin/open');
    expect(started.single.$2, ['-a', app.path, '/p/a.dart']);
  }, testOn: '!windows');
}
