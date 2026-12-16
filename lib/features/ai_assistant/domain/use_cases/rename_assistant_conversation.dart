import '../entities/assistant_conversation.dart';
import '../repositories/assistant_repository.dart';

class RenameAssistantConversation {
  const RenameAssistantConversation(this._repository);

  final AssistantRepository _repository;

  Future<AssistantConversation?> call({
    required String id,
    required String title,
  }) => _repository.renameConversation(id: id, title: title.trim());
}
