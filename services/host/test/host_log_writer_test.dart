import 'dart:io';

import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/stale_turn_recovery.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late File file;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cf_hostlog_');
    file = File('${dir.path}/host.log');
  });
  tearDown(() => dir.delete(recursive: true));

  group('HostLog', () {
    test('appends timestamped, redacted lines and keeps old ones', () {
      file.writeAsStringSync('line from an earlier run\n');
      HostLog(file.path)
        ..info('auto', 'Auto → Claude Opus')
        ..error(
          'tool',
          'Tool error: Bash',
          conversationId: 'c1',
          error: 'exit 1 with Bearer abc.def-123',
        );
      final lines = file.readAsLinesSync();
      expect(lines.first, 'line from an earlier run');
      expect(lines[1], matches(RegExp(r'^\d{4}-\d\d-\d\dT.* INFO \[auto\] ')));
      expect(lines[2], contains('ERROR [tool] Tool error: Bash'));
      expect(lines[2], contains('[conversation c1]'));
      expect(lines[2], contains('Bearer [REDACTED]'));
      expect(lines[2], isNot(contains('abc.def-123')));
    });

    test('rotates a large log at startup only', () {
      file.writeAsStringSync('x' * 200);
      final log = HostLog(file.path, maxBytes: 100);
      log.info('host', 'before rotation');
      expect(File('${file.path}.1').existsSync(), isFalse);
      log.rotateIfLarge();
      expect(File('${file.path}.1').lengthSync(), greaterThan(200));
      log.info('host', 'starting');
      expect(file.readAsLinesSync(), hasLength(1));
    });

    test('never throws when the log cannot be written', () {
      final log = HostLog('${dir.path}/missing/dir/host.log');
      expect(() => log.error('x', 'y'), returnsNormally);
    });

    test('keeps the first lines of a stack trace', () {
      HostLog(file.path).error('turn', 'boom', stack: StackTrace.current);
      final text = file.readAsStringSync();
      expect(text, contains('ERROR [turn] boom'));
      expect(text, contains('\n    #0'));
    });
  });

  test(
    'a turn interrupted by a Host restart is marked failed and logged',
    () async {
      final db = CodeFusionDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.now().toUtc();
      await db.upsertProject(
        Project(
          id: 'p',
          name: 'p',
          rootPath: '/tmp/p',
          createdAt: now,
          updatedAt: now,
        ),
      );
      for (final (id, status) in [
        ('busy', ConversationStatus.working),
        ('asking', ConversationStatus.waitingForPermission),
        ('done', ConversationStatus.completed),
      ]) {
        await db.upsertConversation(
          Conversation(
            id: id,
            projectId: 'p',
            title: id,
            status: status,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      final ids = await StaleTurnRecovery(db, HostLog(file.path)).run();

      expect(ids, unorderedEquals(['busy', 'asking']));
      expect(
        (await db.getConversation('busy'))!.status,
        ConversationStatus.failed,
      );
      expect(
        (await db.getConversation('done'))!.status,
        ConversationStatus.completed,
      );
      final msgs = await db.listMessages('busy');
      expect(msgs.single.text, StaleTurnRecovery.message);
      expect(file.readAsStringSync(), contains('[conversation asking]'));
    },
  );
}
