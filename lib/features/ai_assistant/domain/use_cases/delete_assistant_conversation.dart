import '../repositories/assistant_repository.dart';

class DeleteAssistantConversation {
  const DeleteAssistantConversation(this._repository);

  final AssistantRepository _repository;

  Future<bool> call(String id) => _repository.deleteConversation(id);
}
