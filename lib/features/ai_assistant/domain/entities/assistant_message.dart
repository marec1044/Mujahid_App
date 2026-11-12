import 'assistant_answer.dart';

enum MessageRole { user, assistant }

class AssistantMessage {
  const AssistantMessage({
    required this.id,
    required this.text,
    required this.role,
    required this.createdAt,
    this.answer,
  });

  final String id;
  final String text;
  final MessageRole role;
  final DateTime createdAt;
  final AssistantAnswer? answer;

  bool get isFromUser => role == MessageRole.user;
}
