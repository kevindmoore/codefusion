import 'dart:async';

import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:core/core.dart';

/// Keeps this client's project and conversation lists in step with the
/// Host, which broadcasts every create/update/delete to all connected
/// clients (desktop and phone). Local writes go through the same upsert so
/// a change is applied once whether its event or its reply arrives first.
extension WorkspaceSyncEvents on WorkspaceStore {
  /// Applies a Host sync event. Returns false for events it doesn't own.
  bool applySyncEvent(HostEnvelope env) {
    final payload = env.payload;
    switch (env.method) {
      case HostMethods.eventConversationUpdated:
        final raw = payload['conversation'];
        if (raw is! Map) return true;
        upsertConversation(
          Conversation.fromJson(raw.cast<String, Object?>()),
          fromHost: true,
        );
        return true;
      case HostMethods.eventConversationDeleted:
        final id = payload['id'];
        if (id is String) removeConversation(id);
        return true;
      case HostMethods.eventPermissionDangerChanged:
        final id = payload['projectId'];
        if (id is String) {
          dangerProjects.apply(id, enabled: payload['enabled'] == true);
        }
        return true;
      case HostMethods.eventProjectUpdated:
        final raw = payload['project'];
        if (raw is! Map) return true;
        upsertProject(Project.fromJson(raw.cast<String, Object?>()));
        return true;
      case HostMethods.eventProjectRemoved:
        final id = payload['id'];
        if (id is String) removeProjectLocal(id);
        return true;
      default:
        return false;
    }
  }

  /// Inserts [conv] into its project's list in creation order (pinned first,
  /// then oldest-to-newest `createdAt`), or replaces the existing entry with
  /// the same id in place.
  ///
  /// With [fromHost], the live turn state ([Conversation.status] and
  /// [Conversation.nativeSessionId]) is kept from the local copy: it is
  /// driven by `agent.delta` events, and the Host's stored row can lag.
  void upsertConversation(Conversation conv, {bool fromHost = false}) {
    final next = <String, List<Conversation>>{};
    var replaced = false;
    for (final entry in conversationsByProject.value.entries) {
      final list = <Conversation>[];
      for (final c in entry.value) {
        if (c.id != conv.id) {
          list.add(c);
        } else if (entry.key == conv.projectId) {
          replaced = true;
          list.add(
            fromHost
                ? conv.copyWith(
                    status: c.status,
                    nativeSessionId: c.nativeSessionId ?? conv.nativeSessionId,
                  )
                : conv,
          );
        }
      }
      next[entry.key] = list;
    }
    if (!replaced) {
      next[conv.projectId] = [...?next[conv.projectId], conv];
    }
    next[conv.projectId]?.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      final byCreated = a.createdAt.compareTo(b.createdAt);
      if (byCreated != 0) return byCreated;
      return a.id.compareTo(b.id);
    });
    conversationsByProject.value = next;
  }

  /// Removes conversation [id] wherever it is; if it was selected, selects
  /// the next visible conversation in the same project.
  void removeConversation(String id) {
    String? projectId;
    final next = <String, List<Conversation>>{};
    for (final entry in conversationsByProject.value.entries) {
      if (entry.value.any((c) => c.id == id)) projectId = entry.key;
      next[entry.key] = entry.value.where((c) => c.id != id).toList();
    }
    if (projectId == null) return;
    conversationsByProject.value = next;
    forgetTranscript(id);
    drafts.forget(id);
    if (selectedConversationId.value == id) {
      final remaining = visibleConversationsFor(projectId);
      if (remaining.isEmpty) {
        selectedConversationId.value = null;
      } else {
        // Its transcript may have been dropped from memory; load it.
        unawaited(
          selectConversation(remaining.first.id).catchError((Object _) {}),
        );
      }
    }
  }

  /// Inserts or replaces [project] by id.
  void upsertProject(Project project) {
    final list = projects.value;
    final exists = list.any((p) => p.id == project.id);
    projects.value = exists
        ? [for (final p in list) p.id == project.id ? project : p]
        : [...list, project];
  }
}
