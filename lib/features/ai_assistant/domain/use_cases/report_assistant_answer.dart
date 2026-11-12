import '../repositories/assistant_repository.dart';

class ReportAssistantAnswer {
  const ReportAssistantAnswer(this._repository);

  final AssistantRepository _repository;

  Future<void> call({required String messageId, required String reason}) =>
      _repository.reportAnswer(messageId: messageId, reason: reason);
}
