import 'package:codefusion_host/src/host_log.dart';
import 'package:core/core.dart';
import 'package:persistence/persistence.dart';
import 'package:providers/providers.dart';

/// The conversation work an Auto turn needs around the router's decision:
/// the earlier request it classifies with, moving the conversation to the
/// chosen provider, and showing the decision before the provider starts.
class AutoTurnSupport {
  AutoTurnSupport({
    required this.db,
    required this.emitEvent,
    required this.log,
  });

  final CodeFusionDatabase db;
  final void Function(String method, Map<String, Object?> payload) emitEvent;
  final HostLog log;

  /// The user message before the one being sent, trimmed, or `null`.
  Future<String?> earlierRequest(String convId) async {
    final users = [
      for (final m in await db.listMessages(convId))
        if (m.role == 'user') m.text,
    ];
    if (users.length < 2) return null;
    final text = users[users.length - 2].replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isEmpty) return null;
    return text.length > 400 ? '${text.substring(0, 400)}…' : text;
  }

  /// Builds a context handoff from prior messages before [currentPrompt] when
  /// a turn starts without a provider session (e.g. after a manual provider
  /// switch or on a stateless provider). Returns `null` when there are no
  /// earlier messages.
  Future<String?> buildTranscriptHandoff(
    String convId, {
    required ProviderKind to,
    ProviderKind? from,
    String? currentPrompt,
  }) async {
    final messages = await db.listMessages(convId);
    final cut = currentPrompt != null
        ? messages.lastIndexWhere(
            (m) => m.role == 'user' && m.text == currentPrompt,
          )
        : messages.length - 1;
    final earlier = cut <= 0
        ? const <ConversationMessage>[]
        : messages.sublist(0, cut);
    final recent = [
      for (final m in earlier.reversed)
        if (m.role == 'user' || m.role == 'assistant') '${m.role}: ${m.text}',
    ].take(8).toList().reversed.toList();
    if (recent.isEmpty) return null;
    final conv = await db.getConversation(convId);
    return ContextHandoffBuilder.buildHandoffPrompt(
      fromProvider: from ?? to,
      toProvider: to,
      conversationTitle: conv?.title ?? '',
      recentMessages: recent,
    );
  }

  /// Moves an Auto conversation to [to] (keeping the model on Auto) and
  /// returns a handoff summary of the conversation for the new provider.
  Future<String> moveToProvider(
    String convId, {
    required ProviderKind from,
    required ProviderKind to,
  }) async {
    final handoff = await buildTranscriptHandoff(convId, from: from, to: to);
    final conv = await db.getConversation(convId);
    if (conv != null) {
      final updated = conv.copyWith(
        provider: to,
        nativeSessionId: null,
        model: RoutingDecision.autoModelId,
        effort: null,
        updatedAt: DateTime.now().toUtc(),
      );
      await db.upsertConversation(updated);
      emitEvent(HostMethods.eventConversationUpdated, {
        'conversation': updated.toJson(),
      });
    }
    return handoff ??
        ContextHandoffBuilder.buildHandoffPrompt(
          fromProvider: from,
          toProvider: to,
          conversationTitle: conv?.title ?? '',
          recentMessages: const [],
        );
  }

  /// Records and shows the Auto decision before the provider starts, so the
  /// user sees which provider and model are about to run.
  Future<void> announce(String convId, RoutingDecision decision) async {
    final now = DateTime.now().toUtc();
    final summary = decision.summary;
    final route = '$summary [conversation $convId]';
    decision.fallback ? log.warn('auto', route) : log.info('auto', route);
    await db.appendMessage(
      ConversationMessage(
        id: 'route-${now.microsecondsSinceEpoch}',
        conversationId: convId,
        role: 'routing',
        text: summary,
        createdAt: now,
      ),
    );
    emitEvent(HostMethods.eventAgentDelta, {
      'conversationId': convId,
      'role': 'routing',
      'text': summary,
      'routingDecision': decision.toJson(),
      'done': false,
    });
  }
}
