import 'dart:io';

import 'package:codefusion_host/src/host_service.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';

void main() {
  test('host.logTail returns the redacted tail of the Host log', () async {
    final tempDir = Directory.systemTemp.createTempSync('cf_host_log_');
    addTearDown(() => tempDir.deleteSync(recursive: true));
    final logFile = File('${tempDir.path}/host.log');
    logFile.writeAsStringSync(
      [
        for (var i = 0; i < 10; i++) 'line $i',
        'API_KEY=supersecretvalue',
      ].join('\n'),
    );

    final db = CodeFusionDatabase(NativeDatabase.memory());
    final host = CodeFusionHostService(db: db, hostLogPath: logFile.path);
    await host.start();
    final client = HostClient(Uri.parse('ws://127.0.0.1:${host.port}'));
    await client.connect();
    addTearDown(() async {
      await client.dispose();
      await host.stop();
      await db.close();
    });

    final tail = await client.tailHostLog(maxLines: 3);
    expect(tail.exists, isTrue);
    expect(tail.path, logFile.path);
    expect(tail.lines, ['line 8', 'line 9', 'API_KEY=[REDACTED]']);

    logFile.deleteSync();
    final missing = await client.tailHostLog();
    expect(missing.exists, isFalse);
    expect(missing.lines, isEmpty);
  });
}
