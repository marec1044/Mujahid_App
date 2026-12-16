import '../entities/assistant_conversation.dart';
import '../repositories/assistant_repository.dart';

class GetAssistantConversation {
  const GetAssistantConversation(this._repository);

  final AssistantRepository _repository;

  Future<AssistantConversation?> call(String id) =>
      _repository.openConversation(id);
}
