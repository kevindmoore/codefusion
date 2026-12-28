import 'package:freezed_annotation/freezed_annotation.dart';

part 'conversation.freezed.dart';
part 'conversation.g.dart';

enum ConversationStatus {
  idle,
  working,
  waitingForPermission,
  waitingForInput,
  reviewReady,
  completed,
  failed,
}

enum ProviderKind { claudeCode, codex, antigravity, grok, openCode, lmStudio }

@freezed
abstract class Conversation with _$Conversation {
  const factory Conversation({
    required String id,
    required String projectId,
    required String title,
    @Default(ProviderKind.claudeCode) ProviderKind provider,
    String? model,
    String? effort,
    String? nativeSessionId,
    String? worktreePath,
    @Default(ConversationStatus.idle) ConversationStatus status,
    @Default(false) bool isHidden,
    @Default(false) bool isArchived,
    @Default(false) bool isPinned,
    @Default(false) bool lifeosEnabled,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) = _Conversation;

  factory Conversation.fromJson(Map<String, Object?> json) =>
      _$ConversationFromJson(json);
}
