import '../entities/assistant_conversation.dart';
import '../repositories/assistant_repository.dart';

class GetAssistantConversations {
  const GetAssistantConversations(this._repository);

  final AssistantRepository _repository;

  Future<List<AssistantConversation>> call() => _repository.getConversations();
}
