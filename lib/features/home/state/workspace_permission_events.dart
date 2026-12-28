import 'dart:async';

import 'package:codefusion/features/home/state/workspace_store.dart';
import 'package:host_client/host_client.dart';

/// Permission prompts and questions from the Host: live as they are sent,
/// and caught up on every connect.
extension WorkspacePermissionEvents on WorkspaceStore {
  /// Whether the project of [conversationId] is in danger mode.
  bool inDangerMode(String conversationId) =>
      conversationsByProject.value.entries.any(
        (e) =>
            dangerProjects.ids.value.contains(e.key) &&
            e.value.any((c) => c.id == conversationId),
      );

  /// One `permission.requested` payload: answered at once when its project
  /// is in danger mode (never an agent's question or an `rm -rf`), else shown
  /// with a notification. The Host answers these itself; doing it here too
  /// covers a prompt sent just before danger mode went on, and an older
  /// Host.
  void handlePermissionRequested(Map<String, Object?> payload) {
    final permission = PendingPermission.fromPayload(payload);
    if (inDangerMode(permission.conversationId) && !permission.needsUser) {
      if (client.isConnected) {
        unawaited(client.respondToPermission(permission.requestId, true));
      }
      return;
    }
    if (pendingPermissions.value.any(
      (p) => p.requestId == permission.requestId,
    )) {
      return;
    }
    pendingPermissions.value = [...pendingPermissions.value, permission];
    final notif = notifications;
    if (notif != null) {
      unawaited(
        notif.notifyPermissionRequired(
          conversationId: permission.conversationId,
          toolName: permission.toolName,
          description: permission.description,
          isQuestion: permission.isQuestion,
        ),
      );
    }
  }

  /// Matches the prompts to the Host's open ones after a connect. A phone
  /// the OS suspended, or an app opened after the prompt was sent, never got
  /// the event, so the prompt sat unseen on the Mac. Prompts answered
  /// elsewhere meanwhile are dropped. An older Host without the list keeps
  /// what is shown.
  Future<void> syncPendingPermissions() async {
    await dangerProjects.sync();
    final List<Map<String, Object?>> open;
    try {
      open = await client.pendingPermissionRequests();
    } catch (_) {
      return;
    }
    final openIds = {for (final p in open) p['requestId']};
    pendingPermissions.value = pendingPermissions.value
        .where((p) => openIds.contains(p.requestId))
        .toList();
    open.forEach(handlePermissionRequested);
  }
}
