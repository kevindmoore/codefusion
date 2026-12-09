import 'package:codefusion_host/src/host_path_policy.dart';
import 'package:core/core.dart';
import 'package:path/path.dart' as p;
import 'package:persistence/persistence.dart';

/// Registers, updates and removes projects. A project root is what
/// [HostPathPolicy] grants file access to, so roots are validated here.
class HostProjectHandler {
  HostProjectHandler({
    required this.db,
    required this.emitEvent,
    required this.nextId,
  });

  final CodeFusionDatabase db;
  final void Function(String method, Map<String, Object?> payload) emitEvent;
  final String Function(String prefix) nextId;

  Future<Map<String, Object?>> handle(
    String method,
    Map<String, Object?> payload,
  ) async {
    switch (method) {
      case HostMethods.projectList:
        final list = await db.listProjects();
        return {'projects': list.map((e) => e.toJson()).toList()};

      case HostMethods.projectAdd:
        final rootPath = HostPathPolicy.requireProjectRoot(
          payload['rootPath'] as String,
        );
        final now = DateTime.now().toUtc();
        // Opening a folder that is already a project returns that project
        // (un-archiving it) instead of inserting a second row, which the
        // unique root_path constraint would reject.
        final existing = (await db.listProjects())
            .where((e) => e.rootPath == rootPath)
            .firstOrNull;
        if (existing != null) {
          var reopened = existing;
          if (existing.isArchived) {
            reopened = existing.copyWith(isArchived: false, updatedAt: now);
            await db.upsertProject(reopened);
          }
          emitEvent(HostMethods.eventProjectUpdated, {
            'project': reopened.toJson(),
          });
          return {'project': reopened.toJson()};
        }
        final project = Project(
          id: nextId('proj'),
          name: (payload['name'] as String?) ?? p.basename(rootPath),
          rootPath: rootPath,
          createdAt: now,
          updatedAt: now,
        );
        await db.upsertProject(project);
        await db.upsertConversation(
          Conversation(
            id: nextId('conv'),
            projectId: project.id,
            title: 'New Conversation',
            provider: ProviderKind.claudeCode,
            createdAt: now,
            updatedAt: now,
          ),
        );
        emitEvent(HostMethods.eventProjectUpdated, {
          'project': project.toJson(),
        });
        return {'project': project.toJson()};

      case HostMethods.projectRemove:
        final removedId = payload['id'] as String;
        final removed = await db.deleteProject(removedId);
        emitEvent(HostMethods.eventProjectRemoved, {'id': removedId});
        return {'deleted': removed};

      case HostMethods.projectUpdate:
        final project = Project.fromJson(
          (payload['project'] as Map).cast<String, Object?>(),
        ).copyWith(updatedAt: DateTime.now().toUtc());
        HostPathPolicy.requireProjectRoot(project.rootPath);
        await db.upsertProject(project);
        emitEvent(HostMethods.eventProjectUpdated, {
          'project': project.toJson(),
        });
        return {'project': project.toJson()};

      default:
        throw UnsupportedError('Unknown project method: $method');
    }
  }
}
