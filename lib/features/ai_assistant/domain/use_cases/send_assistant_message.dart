import '../entities/assistant_message.dart';
import '../repositories/assistant_repository.dart';

class SendAssistantMessage {
  const SendAssistantMessage(this._repository);

  final AssistantRepository _repository;

  Future<AssistantMessage> call({
    required String conversationId,
    required String text,
    List<AssistantMessage> conversationHistory = const [],
  }) => _repository.sendMessage(
    conversationId: conversationId,
    text: text,
    conversationHistory: conversationHistory,
  );
}
