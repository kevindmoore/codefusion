import 'package:core/core.dart';
import 'package:signals/signals_flutter.dart';

/// What the app knows about usage: each conversation's context size, and the
/// account-wide subscription limits (the same in every conversation).
class UsageTracker {
  final byConversation = signal<Map<String, UsageSnapshot>>({});

  /// Only [UsageSnapshot.fiveHour] and [UsageSnapshot.sevenDay] are used.
  final limits = signal<UsageSnapshot?>(null);

  /// Applies an `agent.usage` event payload.
  void apply(Map<String, Object?> payload) {
    final id = payload['conversationId'] as String?;
    final raw = payload['usage'];
    if (id == null || raw is! Map) return;
    final incoming = UsageSnapshot.fromJson(raw.cast<String, Object?>());

    if (incoming.fiveHour != null || incoming.sevenDay != null) {
      limits.value = (limits.value ?? const UsageSnapshot()).merge(
        UsageSnapshot(fiveHour: incoming.fiveHour, sevenDay: incoming.sevenDay),
      );
    }

    final context = UsageSnapshot(
      contextTokens: incoming.contextTokens,
      contextWindow: incoming.contextWindow,
      model: incoming.model,
    );
    if (context.isEmpty && context.model == null) return;
    var current = byConversation.value[id] ?? const UsageSnapshot();
    // A different model has a different window; wait for its result to say.
    if (context.model != null &&
        current.model != null &&
        context.model != current.model &&
        context.contextWindow == null) {
      current = UsageSnapshot(contextTokens: current.contextTokens);
    }
    byConversation.value = {
      ...byConversation.value,
      id: current.merge(context),
    };
  }

  /// The conversation's usage, with the account limits attached when
  /// [withLimits]. The limits are the Claude subscription's, so only Claude
  /// chats ask for them.
  UsageSnapshot? forConversation(String? id, {bool withLimits = true}) {
    final ctx = id == null ? null : byConversation.value[id];
    final lim = withLimits ? limits.value : null;
    if (ctx == null && lim == null) return null;
    return (ctx ?? const UsageSnapshot()).merge(lim ?? const UsageSnapshot());
  }
}
