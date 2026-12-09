import 'dart:io';

import 'package:codefusion_host/src/host_project_handler.dart';
import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';

void main() {
  late CodeFusionDatabase db;
  late Directory dir;
  late HostProjectHandler handler;
  var seq = 0;

  setUp(() {
    db = CodeFusionDatabase(NativeDatabase.memory());
    dir = Directory.systemTemp.createTempSync('cf_project_add_');
    handler = HostProjectHandler(
      db: db,
      emitEvent: (_, _) {},
      nextId: (prefix) => '$prefix-${seq++}',
    );
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<Project> add() async {
    final res = await handler.handle(HostMethods.projectAdd, {
      'rootPath': dir.path,
    });
    return Project.fromJson((res['project'] as Map).cast<String, Object?>());
  }

  test('adding a folder that is already a project returns it', () async {
    final first = await add();
    final second = await add();

    expect(second.id, first.id);
    expect(await db.listProjects(), hasLength(1));
    expect(await db.listConversations(first.id), hasLength(1));
  });

  test('re-adding an archived project un-archives it', () async {
    final first = await add();
    await db.upsertProject(first.copyWith(isArchived: true));

    final reopened = await add();

    expect(reopened.id, first.id);
    expect(reopened.isArchived, isFalse);
    expect((await db.listProjects()).single.isArchived, isFalse);
  });
}
