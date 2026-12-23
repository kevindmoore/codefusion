import 'package:core/core.dart';
import 'package:drift/native.dart';
import 'package:persistence/persistence.dart';
import 'package:test/test.dart';

void main() {
  test(
    'CodeFusionDatabase CRUD for projects, conversations, and runners',
    () async {
      final db = CodeFusionDatabase(NativeDatabase.memory());
      final now = DateTime.now().toUtc();

      final project = Project(
        id: 'proj-1',
        name: 'CodeFusion',
        rootPath: '/tmp/codefusion',
        isFavorite: true,
        createdAt: now,
        updatedAt: now,
      );
      await db.upsertProject(project);

      final projects = await db.listProjects();
      expect(projects.length, 1);
      expect(projects.first.name, 'CodeFusion');

      final conv = Conversation(
        id: 'conv-1',
        projectId: 'proj-1',
        title: 'Initial Architecture',
        provider: ProviderKind.claudeCode,
        model: 'sonnet',
        effort: 'high',
        status: ConversationStatus.working,
        createdAt: now,
        updatedAt: now,
      );
      await db.upsertConversation(conv);

      final convs = await db.listConversations('proj-1');
      expect(convs.length, 1);
      expect(convs.first.provider, ProviderKind.claudeCode);
      expect(convs.first.model, 'sonnet');
      expect(convs.first.effort, 'high');
      expect(convs.first.status, ConversationStatus.working);

      await db.resetStaleWorkingConversations();
      final afterReset = await db.listConversations('proj-1');
      expect(afterReset.first.status, ConversationStatus.idle);

      await db.upsertRunner(
        const RunnerConfig(
          id: 'run-1',
          projectId: 'proj-1',
          name: 'Flutter Test',
          executable: 'flutter',
          arguments: ['test'],
          moduleId: 'flutter',
        ),
      );
      final runners = await db.listRunners('proj-1');
      expect(runners.length, 1);
      expect(runners.first.arguments, ['test']);

      await db.close();
    },
  );

  test(
    'a project set aside for later stays so, also after an upgrade',
    () async {
      // A database from before the Later tab (schema 4) with one project.
      final db = CodeFusionDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute('''
            CREATE TABLE projects (
              id TEXT NOT NULL, name TEXT NOT NULL,
              root_path TEXT NOT NULL UNIQUE,
              is_favorite INTEGER NOT NULL DEFAULT 0,
              is_collapsed INTEGER NOT NULL DEFAULT 0,
              is_archived INTEGER NOT NULL DEFAULT 0,
              preferred_provider TEXT, preferred_model TEXT,
              preferred_external_editor TEXT,
              created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
              PRIMARY KEY (id))''');
            raw.execute(
              "INSERT INTO projects (id, name, root_path, created_at, "
              "updated_at) VALUES ('old', 'Old', '/tmp/old', 0, 0)",
            );
            raw.execute('PRAGMA user_version = 4');
          },
        ),
      );
      expect((await db.listProjects()).single.isLater, isFalse);

      final now = DateTime.utc(2026, 12, 21);
      await db.upsertProject(
        Project(
          id: 'p1',
          name: 'Someday',
          rootPath: '/tmp/someday',
          isLater: true,
          createdAt: now,
          updatedAt: now,
        ),
      );
      final byId = {for (final p in await db.listProjects()) p.id: p};
      expect(byId['p1']!.isLater, isTrue);
      expect(byId['old']!.isLater, isFalse);
      await db.close();
    },
  );

  test('listConversations stays in creation order even after updating an older conversation', () async {
    final db = CodeFusionDatabase(NativeDatabase.memory());
    final t1 = DateTime.utc(2026, 12, 1, 10);
    final t2 = DateTime.utc(2026, 12, 1, 11);
    final t3 = DateTime.utc(2026, 12, 1, 12);

    await db.upsertProject(
      Project(
        id: 'p1',
        name: 'Demo',
        rootPath: '/tmp/demo',
        createdAt: t1,
        updatedAt: t1,
      ),
    );
    await db.upsertConversation(
      Conversation(
        id: 'c1',
        projectId: 'p1',
        title: 'First',
        createdAt: t1,
        updatedAt: t3,
      ),
    );
    await db.upsertConversation(
      Conversation(
        id: 'c2',
        projectId: 'p1',
        title: 'Second',
        createdAt: t2,
        updatedAt: t2,
      ),
    );

    final convs = await db.listConversations('p1');
    expect(convs.map((c) => c.id), ['c1', 'c2']);
    await db.close();
  });
}
