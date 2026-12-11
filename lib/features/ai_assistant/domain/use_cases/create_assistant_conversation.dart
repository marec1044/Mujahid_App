import '../entities/assistant_conversation.dart';
import '../repositories/assistant_repository.dart';

class CreateAssistantConversation {
  const CreateAssistantConversation(this._repository);

  final AssistantRepository _repository;

  Future<AssistantConversation> call() => _repository.createConversation();
}
