import 'assistant_message.dart';

class AssistantConversation {
  const AssistantConversation({
    required this.id,
    required this.title,
    required this.messages,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final List<AssistantMessage> messages;
  final DateTime updatedAt;
}
