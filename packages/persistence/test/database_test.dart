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
}
