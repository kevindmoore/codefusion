import 'dart:io';

import 'package:codefusion_host/src/project_file_finder.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;

  void write(String name) => File(p.join(dir.path, name))
    ..createSync(recursive: true)
    ..writeAsStringSync('x');

  Future<List<String>> find(String name) async => [
    for (final f in await ProjectFileFinder.find(dir.path, name))
      p.posix.joinAll(p.split(p.relative(f, from: dir.path))),
  ]..sort();

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cf_find_');
    Process.runSync('git', ['init', '-q'], workingDirectory: dir.path);
    write('.gitignore');
    File(p.join(dir.path, '.gitignore')).writeAsStringSync('build/\n');
    for (final f in [
      'main.dart',
      'lib/main.dart',
      'lib/auth/login.dart',
      'test/auth/login.dart',
      'lib/my_login.dart',
      'build/out.txt',
    ]) {
      write(f);
    }
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('an exact path wins over files that end the same way', () async {
    expect(await find('main.dart'), ['main.dart']);
    expect(await find('./lib/main.dart'), ['lib/main.dart']);
    expect(await find(p.join(dir.path, 'lib', 'main.dart')), ['lib/main.dart']);
  });

  test('a shortened path finds every file it can mean', () async {
    expect(await find('login.dart'), [
      'lib/auth/login.dart',
      'test/auth/login.dart',
    ]);
    expect(await find('lib/auth/login.dart'), ['lib/auth/login.dart']);
  });

  test('ignored, deleted, missing and outside files', () async {
    expect(await find('build/out.txt'), ['build/out.txt']);
    expect(await find('out.txt'), isEmpty);
    Process.runSync('git', ['add', '-A'], workingDirectory: dir.path);
    File(p.join(dir.path, 'lib/my_login.dart')).deleteSync();
    expect(await find('my_login.dart'), isEmpty);
    expect(await find('nope.dart'), isEmpty);
    expect(await find('../secret.txt'), isEmpty);
    expect(await find('/etc/hosts'), isEmpty);
  });
}
