import 'dart:io';

import 'package:codefusion_host/src/file_text_editor.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('cf_edit'));
  tearDown(() => dir.delete(recursive: true));

  test(
    'read then save keeps the exact text, trailing newline included',
    () async {
      final f = File('${dir.path}/a.dart')
        ..writeAsStringSync('void main() {}\n');
      final r = await FileTextEditor.read(f.path);
      expect(r['content'], 'void main() {}\n');
      final w = await FileTextEditor.write(
        f.path,
        'void main() { print(1); }\n',
        expectedModifiedMs: r['modifiedMs'] as int,
      );
      expect(w['saved'], isTrue);
      expect(f.readAsStringSync(), 'void main() { print(1); }\n');
    },
  );

  test('CRLF files are edited with \\n and saved back with \\r\\n', () async {
    final f = File('${dir.path}/w.txt')..writeAsStringSync('a\r\nb\r\n');
    final r = await FileTextEditor.read(f.path);
    expect(r['content'], 'a\nb\n');
    expect(r['crlf'], isTrue);
    await FileTextEditor.write(f.path, 'a\nb\nc\n', crlf: true);
    expect(f.readAsStringSync(), 'a\r\nb\r\nc\r\n');
  });

  test('a file changed since it was opened is not overwritten', () async {
    final f = File('${dir.path}/a.txt')..writeAsStringSync('one');
    final r = await FileTextEditor.read(f.path);
    // Someone else (an agent) saves meanwhile.
    f.writeAsStringSync('two');
    f.setLastModifiedSync(DateTime.now().add(const Duration(seconds: 5)));
    final w = await FileTextEditor.write(
      f.path,
      'mine',
      expectedModifiedMs: r['modifiedMs'] as int,
    );
    expect(w['saved'], isFalse);
    expect(w['conflict'], isTrue);
    expect(f.readAsStringSync(), 'two');
    // Overwrite on purpose.
    final forced = await FileTextEditor.write(
      f.path,
      'mine',
      expectedModifiedMs: r['modifiedMs'] as int,
      force: true,
    );
    expect(forced['saved'], isTrue);
    expect(f.readAsStringSync(), 'mine');
  });

  test('binary, non-UTF-8, large and missing files are refused', () async {
    final bin = File('${dir.path}/b.png')..writeAsBytesSync([137, 80, 0, 1]);
    expect((await FileTextEditor.read(bin.path))['error'], contains('binary'));
    final latin = File('${dir.path}/l.txt')..writeAsBytesSync([0x63, 0xe9]);
    expect((await FileTextEditor.read(latin.path))['error'], contains('UTF-8'));
    final big = File('${dir.path}/big.txt')
      ..writeAsStringSync('x' * (FileTextEditor.maxBytes + 1));
    expect(
      (await FileTextEditor.read(big.path))['error'],
      contains('too large'),
    );
    expect(
      (await FileTextEditor.read('${dir.path}/nope.txt'))['error'],
      contains('no longer exists'),
    );
  });

  // Windows has no execute bit to keep.
  test(
    'an executable script stays executable, and no temp file is left',
    testOn: '!windows',
    () async {
      final f = File('${dir.path}/run.sh')..writeAsStringSync('echo hi\n');
      await Process.run('chmod', ['755', f.path]);
      await FileTextEditor.write(f.path, 'echo bye\n');
      expect(f.statSync().mode & 0x1FF, 0x1ED); // 0755
      expect(dir.listSync().map((e) => e.path.split('/').last), ['run.sh']);
    },
  );

  test('saving through a symlink updates the real file', () async {
    final real = File('${dir.path}/real.txt')..writeAsStringSync('a');
    final link = Link('${dir.path}/link.txt')..createSync(real.path);
    await FileTextEditor.write(link.path, 'b');
    expect(real.readAsStringSync(), 'b');
    expect(FileSystemEntity.isLinkSync(link.path), isTrue);
  });

  test('files inside .git are never written', () async {
    expect(
      () => FileTextEditor.write('${dir.path}/.git/config', 'x'),
      throwsStateError,
    );
  });
}
