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
}
