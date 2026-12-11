import 'dart:io';

import 'package:codefusion_host/src/git_engine.dart';
import 'package:test/test.dart';

Future<void> _git(String dir, List<String> args) async {
  final res = await Process.run('git', args, workingDirectory: dir);
  if (res.exitCode != 0) {
    throw StateError('git ${args.join(' ')} failed: ${res.stderr}');
  }
}

void main() {
  late Directory tempRoot;
  late String repo;
  final engine = GitEngine();

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('cf_git_branch_test_');
    repo = (Directory('${tempRoot.path}/repo')..createSync()).path;
    await _git(repo, ['init', '-b', 'main']);
    await _git(repo, ['config', 'user.email', 'test@example.com']);
    await _git(repo, ['config', 'user.name', 'Test User']);
    File('$repo/a.txt').writeAsStringSync('one\n');
    await _git(repo, ['add', '.']);
    await _git(repo, ['commit', '-m', 'first']);
  });

  tearDown(() => tempRoot.delete(recursive: true));

  test('creates a branch, switches to it, and lists both', () async {
    await engine.createBranch(repo, 'feat/x');
    final branches = await engine.listBranches(repo);
    expect(branches.map((b) => b.name), containsAll(['main', 'feat/x']));
    final current = branches.singleWhere((b) => b.isCurrent);
    expect(current.name, 'feat/x');
    expect(current.lastCommit, isNotEmpty);

    await engine.switchBranch(repo, 'main');
    expect(
      (await engine.listBranches(repo)).singleWhere((b) => b.isCurrent).name,
      'main',
    );
  });

  test('a new branch keeps uncommitted changes', () async {
    File('$repo/a.txt').writeAsStringSync('edited\n');
    await engine.createBranch(repo, 'wip');
    expect(File('$repo/a.txt').readAsStringSync(), 'edited\n');
  });

  test('refuses to switch when changes would be overwritten', () async {
    await engine.createBranch(repo, 'other');
    File('$repo/a.txt').writeAsStringSync('two\n');
    await _git(repo, ['commit', '-am', 'second']);
    await engine.switchBranch(repo, 'main');
    File('$repo/a.txt').writeAsStringSync('local edit\n');

    await expectLater(
      engine.switchBranch(repo, 'other'),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('Could not switch to other'),
        ),
      ),
    );
    expect(File('$repo/a.txt').readAsStringSync(), 'local edit\n');
  });

  test('marks a branch checked out in another worktree', () async {
    final wt = '${tempRoot.path}/repo_wt';
    await _git(repo, ['worktree', 'add', '-b', 'side', wt]);
    final side = (await engine.listBranches(repo))
        .singleWhere((b) => b.name == 'side');
    expect(side.isCurrent, isFalse);
    expect(
      File(side.worktreePath!).resolveSymbolicLinksSync(),
      Directory(wt).resolveSymbolicLinksSync(),
    );
    await expectLater(engine.switchBranch(repo, 'side'), throwsStateError);
  });

  test('an existing branch name cannot be created again', () async {
    await expectLater(engine.createBranch(repo, 'main'), throwsStateError);
  });
}
