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
    expect(
      dir.parent.listSync().whereType<File>().map((f) => f.path),
      isNot(anyElement(endsWith('a.txt'))),
    );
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
