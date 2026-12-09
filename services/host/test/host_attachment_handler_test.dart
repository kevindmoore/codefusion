import 'dart:convert';
import 'dart:io';

import 'package:codefusion_host/src/host_attachment_handler.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late HostAttachmentHandler handler;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cf_attach_');
    handler = HostAttachmentHandler(dir: dir, maxBytes: 1000);
  });

  tearDown(() => dir.delete(recursive: true));

  Future<Map<String, Object?>> upload(
    String name,
    List<int> bytes, {
    String conv = 'conv-1',
  }) => handler.upload({
    'conversationId': conv,
    'fileName': name,
    'dataBase64': base64Encode(bytes),
  });

  test('saves the bytes on the Host under the original name', () async {
    final res = await upload('Screenshot_1.jpg', [1, 2, 3]);
    final path = res['path']! as String;
    expect(p.isWithin(dir.path, path), isTrue);
    expect(p.basename(path), 'Screenshot_1.jpg');
    expect(await File(path).readAsBytes(), [1, 2, 3]);
  });

  test('two uploads with the same name do not overwrite each other', () async {
    final a = (await upload('image.jpg', [1]))['path']! as String;
    final b = (await upload('image.jpg', [2]))['path']! as String;
    expect(a, isNot(b));
    expect(await File(a).readAsBytes(), [1]);
    expect(await File(b).readAsBytes(), [2]);
  });

  test(
    'names and conversation ids cannot escape the attachments folder',
    () async {
      for (final (conv, name) in [
        ('../../etc', 'passwd'),
        ('conv-1', '../../../evil.sh'),
        ('conv-1', '/tmp/abs.txt'),
        ('conv-1', '..'),
        ('a/../../b', 'x\\..\\y.txt'),
      ]) {
        final path = (await upload(name, [9], conv: conv))['path']! as String;
        expect(p.isWithin(dir.path, path), isTrue, reason: '$conv / $name');
      }
    },
  );

  test('a conversation id of dots is refused, not used as a folder', () async {
    for (final conv in ['.', '..', '...']) {
      await expectLater(
        upload('a.txt', [1], conv: conv),
        throwsArgumentError,
        reason: conv,
      );
    }
    // Where '.', '..' and '...' would have put the file. Only these exact
    // paths: the shared temp folder holds other programs' files too.
    for (final path in [
      '${dir.path}/a.txt',
      '${dir.parent.path}/a.txt',
      '${dir.path}/.../a.txt',
    ]) {
      expect(File(path).existsSync(), isFalse, reason: path);
    }
  });

  test('uploads for a conversation that does not exist are refused', () async {
    final checked = HostAttachmentHandler(
      dir: dir,
      conversationExists: (id) async => id == 'real',
    );
    Future<Map<String, Object?>> up(String conv) => checked.upload({
      'conversationId': conv,
      'fileName': 'a.txt',
      'dataBase64': base64Encode([1]),
    });
    expect((await up('real'))['path'], isA<String>());
    await expectLater(up('made-up'), throwsArgumentError);
  });

  test('refuses a file over the limit and writes nothing', () async {
    await expectLater(
      upload('big.bin', List.filled(1001, 0)),
      throwsArgumentError,
    );
    expect(dir.listSync(recursive: true).whereType<File>(), isEmpty);
  });

  test('deleting a conversation deletes its attachments only', () async {
    final mine = (await upload('a.txt', [1], conv: 'c1'))['path']! as String;
    final other = (await upload('b.txt', [2], conv: 'c2'))['path']! as String;
    await handler.deleteConversation('c1');
    expect(File(mine).existsSync(), isFalse);
    expect(Directory(p.join(dir.path, 'c1')).existsSync(), isFalse);
    expect(File(other).existsSync(), isTrue);
    // Ids that would name the folder itself or its parent do nothing.
    await handler.deleteConversation('..');
    await handler.deleteConversation('.');
    expect(dir.existsSync(), isTrue);
    expect(File(other).existsSync(), isTrue);
  });

  test('pruning removes uploads older than 30 days', () async {
    final now = DateTime.now();
    Directory saved(String conv, DateTime at) =>
        Directory(p.join(dir.path, conv, '${at.microsecondsSinceEpoch}'))
          ..createSync(recursive: true);
    final old = saved('c1', now.subtract(const Duration(days: 31)));
    File(p.join(old.path, 'old.txt')).writeAsStringSync('x');
    final fresh = saved('c2', now.subtract(const Duration(days: 29)));
    File(p.join(fresh.path, 'fresh.txt')).writeAsStringSync('x');

    await handler.prune(now: now);
    expect(old.existsSync(), isFalse);
    expect(Directory(p.join(dir.path, 'c1')).existsSync(), isFalse);
    expect(fresh.existsSync(), isTrue);
  });

  test('the folder is capped by removing the oldest uploads first', () async {
    final capped = HostAttachmentHandler(
      dir: dir,
      maxBytes: 1000,
      maxTotalBytes: 2500,
    );
    final paths = <String>[];
    for (var i = 0; i < 4; i++) {
      final res = await capped.upload({
        'conversationId': 'c$i',
        'fileName': 'f$i.bin',
        'dataBase64': base64Encode(List.filled(1000, i)),
      });
      paths.add(res['path']! as String);
    }
    expect(
      [for (final f in paths) File(f).existsSync()],
      [false, false, true, true],
    );
  });

  test('refuses a missing conversation id or invalid data', () async {
    await expectLater(upload('a.txt', [1], conv: ''), throwsArgumentError);
    await expectLater(
      handler.upload({
        'conversationId': 'c',
        'fileName': 'a.txt',
        'dataBase64': '%%%not base64',
      }),
      throwsArgumentError,
    );
  });
}
