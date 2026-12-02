// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'conversation_message.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ConversationMessage _$ConversationMessageFromJson(Map<String, dynamic> json) =>
    _ConversationMessage(
      id: json['id'] as String,
      conversationId: json['conversationId'] as String,
      role: json['role'] as String,
      text: json['text'] as String,
      toolDetails: json['toolDetails'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );

Map<String, dynamic> _$ConversationMessageToJson(
  _ConversationMessage instance,
) => <String, dynamic>{
  'id': instance.id,
  'conversationId': instance.conversationId,
  'role': instance.role,
  'text': instance.text,
  'toolDetails': instance.toolDetails,
  'createdAt': instance.createdAt.toIso8601String(),
};
