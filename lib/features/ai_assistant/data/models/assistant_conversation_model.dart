import '../../domain/entities/assistant_conversation.dart';
import 'assistant_message_model.dart';

class AssistantConversationModel {
  const AssistantConversationModel({
    required this.id,
    required this.title,
    required this.messages,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final List<AssistantMessageModel> messages;
  final DateTime updatedAt;

  factory AssistantConversationModel.fromEntity(
    AssistantConversation conversation,
  ) => AssistantConversationModel(
    id: conversation.id,
    title: conversation.title,
    messages: conversation.messages
        .map(AssistantMessageModel.fromEntity)
        .toList(growable: false),
    updatedAt: conversation.updatedAt,
  );

  AssistantConversation toEntity() => AssistantConversation(
    id: id,
    title: title,
    messages: messages.map((message) => message.toEntity()).toList(),
    updatedAt: updatedAt,
  );
}
