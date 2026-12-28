import 'package:freezed_annotation/freezed_annotation.dart';

part 'conversation_message.freezed.dart';
part 'conversation_message.g.dart';

@freezed
abstract class ConversationMessage with _$ConversationMessage {
  const factory ConversationMessage({
    required String id,
    required String conversationId,
    required String role, // user | assistant | tool | routing | files
    required String text,
    String? toolDetails,
    required DateTime createdAt,
  }) = _ConversationMessage;

  factory ConversationMessage.fromJson(Map<String, Object?> json) =>
      _$ConversationMessageFromJson(json);
}
