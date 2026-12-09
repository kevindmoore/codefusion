import 'package:codefusion_host/src/git_engine.dart';
import 'package:codefusion_host/src/host_agent_handler.dart';
import 'package:codefusion_host/src/host_intelligence_handler.dart';
import 'package:codefusion_host/src/host_log.dart';
import 'package:codefusion_host/src/permissions/host_permission_handler.dart';
import 'package:codefusion_host/src/provider_availability.dart';
import 'package:codefusion_host/src/routing/host_routing_handler.dart';
import 'package:codefusion_host/src/turn_attribution.dart';
import 'package:codefusion_host/src/turn_files_store.dart';
import 'package:codefusion_host/src/turn_queue.dart';
import 'package:core/core.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';

/// The Host's turn state shared across requests (one running turn per
/// conversation, last turn files, folder overlap, installed providers) and
/// the `conversation.send` / `agent.cancel` methods that use it.
class HostTurnRoutes {
  HostTurnRoutes({
    required this.db,
    required this.providerRegistry,
    required this.permissions,
    required this.emitEvent,
    required this.gitEngine,
    required this.intelligence,
    required this.routing,
    required this.turnFiles,
    required this.log,
  }) : availability = ProviderAvailability(providerRegistry);

  final CodeFusionDatabase db;
  final ProviderRegistry providerRegistry;
  final HostPermissionHandler permissions;
  final void Function(String method, Map<String, Object?> payload) emitEvent;
  final GitEngine gitEngine;
  final HostIntelligenceHandler intelligence;
  final HostRoutingHandler routing;
  final HostLog log;

  /// Each conversation's last turn files, so they survive restarts.
  final TurnFilesStore turnFiles;

  /// One running turn per conversation; a later message waits its turn.
  final ConversationTurnQueue turnQueue = ConversationTurnQueue();

  /// Turns running per folder, so overlapping chats don't share files.
  final FolderTurns folderTurns = FolderTurns();

  /// Which provider CLIs are installed (cached), for Auto routing.
  final ProviderAvailability availability;

  Future<Map<String, Object?>> send(Map<String, Object?> payload) =>
      HostAgentHandler(
        db: db,
        providerRegistry: providerRegistry,
        permissions: permissions,
        emitEvent: emitEvent,
        gitEngine: gitEngine,
        buildTurnContext: intelligence.buildTurnContext,
        turnRouter: routing.router,
        turnQueue: turnQueue,
        turnFiles: turnFiles,
        folderTurns: folderTurns,
        log: log,
        availability: availability,
        interruptTurn: (id) => cancelTurn(id, keepWaiting: true),
      ).sendConversationMessage(payload);

  /// `agent.cancel`: stops the turn and drops the messages waiting behind it.
  Future<Map<String, Object?>> cancel(Map<String, Object?> payload) async {
    final fromApp = ProviderKind.values.byName(
      (payload['provider'] as String?) ?? ProviderKind.claudeCode.name,
    );
    await cancelTurn(payload['conversationId'] as String, fallback: fromApp);
    return {'cancelled': true};
  }

  /// Stops [conversationId]'s turn wherever it is: still being set up (it
  /// then never starts) or running (its process is killed). The provider is
  /// the one the Host chose for the turn; [fallback] (the app's idea, which
  /// under Auto may be stale) is used only when none was chosen yet.
  /// [keepWaiting] keeps the messages waiting behind the turn ("Send now").
  Future<void> cancelTurn(
    String conversationId, {
    ProviderKind? fallback,
    bool keepWaiting = false,
  }) async {
    final chosen = turnQueue.requestCancel(
      conversationId,
      keepWaiting: keepWaiting,
    );
    // A prompt still waiting for the user would hold the turn (and the
    // queue behind it) forever; Stop answers it with a denial.
    permissions.broker.cancelConversation(conversationId);
    final kind = chosen ?? fallback;
    if (kind != null) await providerRegistry.get(kind)?.cancel(conversationId);
  }
}
