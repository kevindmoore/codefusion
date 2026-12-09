import 'dart:io';

import 'package:codefusion_host/src/git_engine.dart';
import 'package:test/test.dart';

/// A deleted folder whose lock file git reads as moved elsewhere (a staged
/// rename), as with apps/mobile/pubspec.lock -> apps/control_panel.
void main() {
  late Directory repo;
  final git = GitEngine();

  Future<String> run(List<String> args) async {
    final res = await Process.run('git', args, workingDirectory: repo.path);
    if (res.exitCode != 0) fail('git ${args.join(' ')}: ${res.stderr}');
    return res.stdout as String;
  }

  setUp(() async {
    repo = await Directory.systemTemp.createTemp('cf_stage_deleted');
    await run(['init', '-q']);
    await run(['config', 'user.email', 'test@codefusion.dev']);
    await run(['config', 'user.name', 'Tester']);
    final lock = List.generate(40, (i) => 'package_$i: 1.0.$i').join('\n');
    for (final (path, text) in [
      ('apps/mobile/lib/main.dart', 'void main() {}\n'),
      ('apps/mobile/test/t.dart', 'void t() {}\n'),
      ('apps/mobile/pubspec.lock', '$lock\n'),
    ]) {
      await File('${repo.path}/$path').create(recursive: true);
      await File('${repo.path}/$path').writeAsString(text);
    }
    await run(['add', '-A']);
    await run(['commit', '-qm', 'init']);

    await Directory('${repo.path}/apps/mobile').delete(recursive: true);
    await File('${repo.path}/apps/cp/pubspec.lock').create(recursive: true);
    await File('${repo.path}/apps/cp/pubspec.lock').writeAsString('$lock\n');
    await run(['add', '--', 'apps/cp', 'apps/mobile/pubspec.lock']);
  });

  tearDown(() => repo.delete(recursive: true));

  test('a staged rename lists its old path as staged too', () async {
    expect(
      await git.listStagedPaths(repo.path),
      containsAll(['apps/cp/pubspec.lock', 'apps/mobile/pubspec.lock']),
    );
  });

  test('staging a folder skips a deletion already staged', () async {
    await git.stageFiles(repo.path, [
      'apps/mobile/lib/main.dart',
      'apps/mobile/test/t.dart',
      'apps/mobile/pubspec.lock',
    ]);
    final status = await run(['status', '--porcelain', '--no-renames']);
    expect(status, contains('D  apps/mobile/lib/main.dart'));
    expect(status, contains('D  apps/mobile/test/t.dart'));
    expect(status, isNot(contains(' D ')));
  });

  test('staging only paths with nothing left to stage is a no-op', () async {
    await git.stageFiles(repo.path, ['apps/mobile/pubspec.lock']);
  });
}
