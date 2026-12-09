import 'dart:io';

import 'package:codefusion_host/src/git_engine.dart';
import 'package:test/test.dart';

Future<void> _git(String dir, List<String> args) async {
  final res = await Process.run(
    'git',
    args,
    workingDirectory: dir,
    runInShell: false,
  );
  if (res.exitCode != 0) {
    throw StateError('git ${args.join(' ')} failed: ${res.stderr}');
  }
}

void main() {
  late Directory tempRoot;
  late GitEngine engine;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('cf_git_push_test_');
    engine = GitEngine();
  });

  tearDown(() async {
    if (tempRoot.existsSync()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('pushes committed changes to the configured remote', () async {
    final remote = Directory('${tempRoot.path}/remote.git')..createSync();
    final local = Directory('${tempRoot.path}/local')..createSync();

    await _git(remote.path, ['init', '--bare', '-b', 'main']);
    await _git(local.path, ['init', '-b', 'main']);
    await _git(local.path, ['config', 'user.email', 'test@example.com']);
    await _git(local.path, ['config', 'user.name', 'Test User']);
    await _git(local.path, ['remote', 'add', 'origin', remote.path]);

    File('${local.path}/hello.txt').writeAsStringSync('hello\n');
    await engine.stageFiles(local.path, const []);
    final sha = await engine.commit(local.path, 'Initial commit');
    await _git(local.path, ['push', '-u', 'origin', 'main']);

    File('${local.path}/hello.txt').writeAsStringSync('hello world\n');
    await engine.stageFiles(local.path, const []);
    final secondSha = await engine.commit(local.path, 'Second commit');
    expect(secondSha, isNot(sha));

    await engine.push(local.path);

    final remoteHead = await Process.run(
      'git',
      ['rev-parse', '--short', 'refs/heads/main'],
      workingDirectory: remote.path,
      runInShell: false,
    );
    expect((remoteHead.stdout as String).trim(), secondSha);
  });

  test(
    'sets upstream automatically when remote exists but branch has none',
    () async {
      final remote = Directory('${tempRoot.path}/remote_no_upstream.git')
        ..createSync();
      final local = Directory('${tempRoot.path}/local_no_upstream')
        ..createSync();

      await _git(remote.path, ['init', '--bare', '-b', 'main']);
      await _git(local.path, ['init', '-b', 'main']);
      await _git(local.path, ['config', 'user.email', 'test@example.com']);
      await _git(local.path, ['config', 'user.name', 'Test User']);
      await _git(local.path, ['remote', 'add', 'origin', remote.path]);

      File('${local.path}/feature.txt').writeAsStringSync('feature\n');
      await engine.stageFiles(local.path, const []);
      final sha = await engine.commit(local.path, 'First commit without -u');

      await engine.push(local.path);

      final remoteHead = await Process.run(
        'git',
        ['rev-parse', '--short', 'refs/heads/main'],
        workingDirectory: remote.path,
        runInShell: false,
      );
      expect((remoteHead.stdout as String).trim(), sha);

      final upstream = await Process.run(
        'git',
        ['rev-parse', '--abbrev-ref', '@{u}'],
        workingDirectory: local.path,
        runInShell: false,
      );
      expect((upstream.stdout as String).trim(), 'origin/main');
    },
  );

  test('throws StateError when no remote is configured', () async {
    final local = Directory('${tempRoot.path}/no_remote')..createSync();
    await _git(local.path, ['init', '-b', 'main']);
    await _git(local.path, ['config', 'user.email', 'test@example.com']);
    await _git(local.path, ['config', 'user.name', 'Test User']);
    File('${local.path}/a.txt').writeAsStringSync('a\n');
    await engine.stageFiles(local.path, const []);
    await engine.commit(local.path, 'Init');

    await expectLater(
      engine.push(local.path),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('git push failed'),
        ),
      ),
    );
  });
}
