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
