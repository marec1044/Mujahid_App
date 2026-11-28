import '../entities/assistant_conversation.dart';
import '../repositories/assistant_repository.dart';

class SearchAssistantConversations {
  const SearchAssistantConversations(this._repository);

  final AssistantRepository _repository;

  Future<List<AssistantConversation>> call(String query) =>
      _repository.getConversations(query: query.trim());
}
