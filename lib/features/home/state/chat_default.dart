import 'package:core/core.dart';

/// The provider, model and effort a new chat starts on, chosen in
/// Settings. [model] may be `auto` to start chats in Auto mode.
class ChatDefault {
  const ChatDefault({required this.provider, required this.model, this.effort});

  final ProviderKind provider;
  final String model;

  /// Null uses the model's own default effort.
  final String? effort;

  /// Saved as `provider|model|effort`, e.g. `claudeCode|opus|high`.
  String encode() => '${provider.name}|$model|${effort ?? ''}';

  /// Null for nothing saved, or a value this version can't read (an
  /// unknown provider), so a bad setting never blocks new chats.
  static ChatDefault? decode(String? saved) {
    if (saved == null || saved.isEmpty) return null;
    final parts = saved.split('|');
    if (parts.length < 2 || parts[1].isEmpty) return null;
    final provider = ProviderKind.values
        .where((p) => p.name == parts[0])
        .firstOrNull;
    if (provider == null) return null;
    final effort = parts.length > 2 && parts[2].isNotEmpty ? parts[2] : null;
    return ChatDefault(provider: provider, model: parts[1], effort: effort);
  }

  ChatDefault withEffort(String? next) =>
      ChatDefault(provider: provider, model: model, effort: next);

  @override
  bool operator ==(Object other) =>
      other is ChatDefault &&
      other.provider == provider &&
      other.model == model &&
      other.effort == effort;

  @override
  int get hashCode => Object.hash(provider, model, effort);
}
