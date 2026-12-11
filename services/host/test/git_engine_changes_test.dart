import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/git_engine.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  final git = GitEngine();

  Future<void> run(List<String> args) async {
    final res = await Process.run('git', args, workingDirectory: dir.path);
    if (res.exitCode != 0) throw StateError('git $args: ${res.stderr}');
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('codefusion-changes-');
    await run(['init', '-b', 'main']);
    await run(['config', 'user.email', 'test@codefusion.dev']);
    await run(['config', 'user.name', 'Tester']);
    await Directory('${dir.path}/src').create();
    await File('${dir.path}/src/old_name.dart')
        .writeAsString(List.generate(30, (i) => 'final v$i = $i;').join('\n'));
    await File('${dir.path}/notes.txt').writeAsString('a\nb\nc\n');
    await run(['add', '.']);
    await run(['commit', '-m', 'base']);
  });

  tearDown(() => dir.delete(recursive: true));

  test('a staged rename lists real paths matching the working tree', () async {
    await run(['mv', 'src/old_name.dart', 'src/new_name.dart']);
    final base = await git.captureBaseline(
      assignmentId: 't',
      repositoryDir: dir.path,
      executionDir: dir.path,
    );

    final files = await git.getChangedFiles(dir.path, base.baseSha);
    final byPath = {for (final f in files) f.path: f.status};
    expect(byPath, {'src/old_name.dart': 'D', 'src/new_name.dart': 'A'});
    for (final f in files) {
      expect(f.path, isNot(contains('=>')));
    }
    final hunks = await git.getFileDiff(
      dir.path,
      base.baseSha,
      'src/new_name.dart',
    );
    expect(hunks, isNotEmpty);
  });

  test('fingerprint changes when a dirty file is re-edited with the same '
      'line counts', () async {
    await File('${dir.path}/notes.txt').writeAsString('a\nB\nc\n');
    final base = await git.captureBaseline(
      assignmentId: 't',
      repositoryDir: dir.path,
      executionDir: dir.path,
    );
    final before = (await git.getChangedFiles(dir.path, base.baseSha)).single;
    final beforePrint = GitEngine.changeFingerprint(dir.path, before);

    // Same +1/-1 counts as before, different content and size.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await File('${dir.path}/notes.txt').writeAsString('a\nBBB\nc\n');
    final after = (await git.getChangedFiles(dir.path, base.baseSha)).single;

    expect(
      '${after.additions}:${after.deletions}',
      '${before.additions}:${before.deletions}',
    );
    expect(GitEngine.changeFingerprint(dir.path, after), isNot(beforePrint));
  });

  test('fingerprint is stable when nothing changed', () async {
    await File('${dir.path}/notes.txt').writeAsString('a\nB\nc\n');
    final base = await git.captureBaseline(
      assignmentId: 't',
      repositoryDir: dir.path,
      executionDir: dir.path,
    );
    final first = (await git.getChangedFiles(dir.path, base.baseSha)).single;
    final second = (await git.getChangedFiles(dir.path, base.baseSha)).single;
    expect(
      GitEngine.changeFingerprint(dir.path, second),
      GitEngine.changeFingerprint(dir.path, first),
    );
  });

  group('index lock held by another git program', () {
    test('staging waits for a short lock to go', () async {
      await File('${dir.path}/notes.txt').writeAsString('a\nb\nc\nd\n');
      final lock = File('${dir.path}/.git/index.lock')..writeAsStringSync('');
      Timer(const Duration(milliseconds: 600), lock.deleteSync);

      await git.stageFiles(dir.path, ['notes.txt']);

      expect(await git.listStagedPaths(dir.path), ['notes.txt']);
    });

    test('a lock that stays is reported with what to do', () async {
      await File('${dir.path}/notes.txt').writeAsString('a\nb\nc\nd\n');
      File('${dir.path}/.git/index.lock').writeAsStringSync('');

      await expectLater(
        git.stageFiles(dir.path, ['notes.txt']),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('delete .git/index.lock'),
          ),
        ),
      );
    });
  });
}
