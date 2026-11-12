import '../../domain/entities/assistant_message.dart';
import '../../domain/entities/assistant_answer.dart';

class AssistantMessageModel {
  const AssistantMessageModel({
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

  factory AssistantMessageModel.fromEntity(AssistantMessage message) =>
      AssistantMessageModel(
        id: message.id,
        text: message.text,
        role: message.role,
        createdAt: message.createdAt,
        answer: message.answer,
      );

  AssistantMessage toEntity() => AssistantMessage(
    id: id,
    text: text,
    role: role,
    createdAt: createdAt,
    answer: answer,
  );
}
