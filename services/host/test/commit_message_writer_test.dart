import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/commit_changes_reader.dart';
import 'package:codefusion_host/src/commit_message_writer.dart';
import 'package:test/test.dart';

import 'fake_router_starter.dart';

void main() {
  late Directory repo;

  String git(List<String> args) {
    final res = Process.runSync('git', args, workingDirectory: repo.path);
    if (res.exitCode != 0) fail('git $args: ${res.stderr}');
    return res.stdout as String;
  }

  void write(String name, String text) =>
      File('${repo.path}/$name').writeAsStringSync(text);

  setUp(() {
    repo = Directory.systemTemp.createTempSync('cf_commit_msg_');
    git(['init', '-q']);
    git(['config', 'user.email', 'test@example.com']);
    git(['config', 'user.name', 'Test']);
  });
  tearDown(() => repo.deleteSync(recursive: true));

  void firstCommit() {
    write('a.txt', 'old\n');
    write('b.txt', 'old\n');
    git(['add', '-A']);
    git(['commit', '-q', '-m', 'Add the first files']);
  }

  const reader = CommitChangesReader();

  test('only the staged changes are read when some are staged', () async {
    firstCommit();
    write('a.txt', 'staged text\n');
    git(['add', 'a.txt']);
    write('b.txt', 'unstaged text\n');
    write('c.txt', 'new text\n');

    final c = (await reader.read(repo.path))!;
    expect(c.files, 'M\ta.txt');
    expect(c.diff, contains('+staged text'));
    expect(c.diff, isNot(contains('unstaged text')));
    expect(c.recentSubjects, 'Add the first files');
  });

  test('everything, new files too, when nothing is staged', () async {
    firstCommit();
    write('a.txt', 'changed text\n');
    write('c.txt', 'new text\n');
    final before = git(['status', '--porcelain']);

    final c = (await reader.read(repo.path))!;
    expect(c.files, 'M\ta.txt\nA\tc.txt');
    expect(c.diff, allOf(contains('+changed text'), contains('new text')));
    expect(git(['status', '--porcelain']), before);
  });

  test('works before the first commit and with nothing to commit', () async {
    expect(await reader.read(repo.path), isNull);
    write('a.txt', 'hello\n');
    expect((await reader.read(repo.path))!.diff, contains('hello'));
    git(['add', '-A']);
    expect((await reader.read(repo.path))!.diff, contains('+hello'));
  });

  test('files that hold secrets are named but not quoted', () async {
    write('.env', 'TOKEN=old-secret\n');
    git(['add', '-A']);
    git(['commit', '-q', '-m', 'init']);
    write('.env', 'TOKEN=hunter2\n');
    write('server.pem', 'hunter2\n');
    write('api.env', 'hunter2\n');

    final c = (await reader.read(repo.path))!;
    expect(c.files, allOf(contains('.env'), contains('server.pem')));
    expect(c.diff, isNot(contains('hunter2')));
    expect(c.diff, isNot(contains('old-secret')));
  });

  test('one huge file does not hide the others', () {
    final cut = CommitChangesReader.fit(['x' * 100000, 'small'], 1000);
    expect(cut.last, 'small');
    expect(cut.first.length, lessThan(1010));
    expect(cut.first, endsWith('[cut]'));
  });

  String answer(String text) => jsonEncode({'is_error': false, 'result': text});

  test(
    'asks Claude without tools or paid keys, and returns the text',
    () async {
      write('a.txt', 'hello\n');
      final starter = FakeRouterStarter(
        () => FakeRouterProcess(stdout: answer('```\nAdd a greeting\n```')),
      );
      final message = await CommitMessageWriter(
        executablePath: 'claude',
        startProcess: starter.call,
      ).write(repo.path);

      expect(message, 'Add a greeting');
      final spawn = starter.spawns.single;
      expect(spawn.args[spawn.args.indexOf('--tools') + 1], '');
      expect(spawn.includeParentEnvironment, isFalse);
      expect(spawn.environment, isNot(contains('ANTHROPIC_API_KEY')));
      expect(spawn.args.join(), isNot(contains('hello')));
    },
  );

  test('what the user typed reaches Claude', () {
    const changes = (files: 'M\ta', diff: 'd', recentSubjects: '');
    expect(
      CommitMessageWriter.prompt(changes, 'fixes #12'),
      contains('fixes #12'),
    );
  });

  test('a failure says why, and a slow CLI is stopped', () async {
    expect(
      () => CommitMessageWriter.parse(
        '{"is_error":true,"result":"Please run /login"}',
        exitCode: 1,
      ),
      throwsA(
        isA<StateError>().having((e) => e.message, 'm', contains('/login')),
      ),
    );
    write('a.txt', 'hello\n');
    final process = FakeRouterProcess(hang: true);
    await expectLater(
      CommitMessageWriter(
        executablePath: 'claude',
        startProcess: FakeRouterStarter(() => process).call,
        timeout: const Duration(milliseconds: 50),
      ).write(repo.path),
      throwsStateError,
    );
    expect(process.killed, [ProcessSignal.sigkill]);
  });
}
