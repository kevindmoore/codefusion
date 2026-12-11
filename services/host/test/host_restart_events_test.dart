import 'dart:async';
import 'dart:io';

import 'package:codefusion_host/src/host_service.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:host_client/host_client.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';
import 'package:test/test.dart';

/// A phone stays on the same HostClient while the Mac's Host restarts. The
/// restarted Host numbers its events from 1 again; the phone must still see
/// them (a chat created on the Mac used to never show up on the phone).
void main() {
  late Directory dir;
  late File dbFile;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cf_restart_');
    dbFile = File('${dir.path}/host.db');
  });

  tearDown(() => dir.delete(recursive: true));

  Future<CodeFusionHostService> startHost({int port = 0}) async {
    final host = CodeFusionHostService(
      db: CodeFusionDatabase(NativeDatabase(dbFile)),
      providerRegistry: ProviderRegistry(),
      hostLogPath: '${dir.path}/host.log',
    );
    await host.start(port: port);
    return host;
  }

  Future<void> until(bool Function() test, String what) async {
    final end = DateTime.now().add(const Duration(seconds: 10));
    while (!test()) {
      if (DateTime.now().isAfter(end)) fail('timed out waiting for $what');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  test('after a Host restart the same client still gets new events', () async {
    var host = await startHost();
    // Windows can't delete the folder while a database in it is open.
    final dbs = [host.db];
    addTearDown(() => Future.wait(dbs.map((db) => db.close())));
    final port = host.port;
    final uri = Uri.parse('ws://127.0.0.1:$port');
    final phone = HostClient(uri);
    final mac = HostClient(uri);
    await phone.connect();
    await mac.connect();

    final seen = <String>[];
    final sub = phone.events.listen((e) {
      if (e.method == HostMethods.eventConversationUpdated) {
        seen.add((e.payload['conversation'] as Map)['title'] as String);
      }
    });
    var lost = 0;
    final lostSub = phone.connectionLost.listen((_) => lost++);

    // Push the phone's event count up before the restart.
    final project = await mac.addProject(dir.path);
    for (var i = 0; i < 5; i++) {
      await mac.createConversation(projectId: project.id, title: 'old $i');
    }
    await until(() => seen.length >= 5, 'events before restart');

    await mac.dispose();
    await host.stop();
    await until(() => lost == 1, 'the phone to notice the drop');

    host = await startHost(port: port);
    dbs.add(host.db);
    await phone.connect();
    final mac2 = HostClient(uri);
    await mac2.connect();
    await mac2.createConversation(projectId: project.id, title: 'news chat');

    await until(() => seen.contains('news chat'), 'the new chat event');

    await sub.cancel();
    await lostSub.cancel();
    await phone.dispose();
    await mac2.dispose();
    await host.stop();
  });

  test('a duplicate Host failing to bind the port does not mark working turns failed', () async {
    final host1 = await startHost();
    final db2 = CodeFusionDatabase(NativeDatabase(dbFile));
    final host2 = CodeFusionHostService(
      db: db2,
      providerRegistry: ProviderRegistry(),
      hostLogPath: '${dir.path}/host.log',
    );
    try {
      final now = DateTime.now().toUtc();
      await host1.db.upsertProject(
        Project(
          id: 'p1',
          name: 'Demo',
          rootPath: dir.path,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await host1.db.upsertConversation(
        Conversation(
          id: 'c1',
          projectId: 'p1',
          title: 'Active chat',
          status: ConversationStatus.working,
          createdAt: now,
          updatedAt: now,
        ),
      );

      await expectLater(
        host2.start(port: host1.port),
        throwsA(isA<SocketException>()),
      );

      final convs = await host1.db.listConversations('p1');
      expect(convs.single.status, ConversationStatus.working);
      expect(await host1.db.listMessages('c1'), isEmpty);
    } finally {
      await db2.close();
      await host1.stop();
      await host1.db.close();
    }
  });
}
