import '../../domain/entities/assistant_conversation.dart';
import '../../domain/entities/assistant_message.dart';
import '../../domain/repositories/assistant_repository.dart';
import '../local/mock_assistant_data_source.dart';
import '../models/assistant_message_model.dart';
import '../remote/assistant_answer_data_source.dart';

class AssistantRepositoryImpl implements AssistantRepository {
  AssistantRepositoryImpl({
    required MockAssistantDataSource dataSource,
    AssistantAnswerDataSource? answerDataSource,
  }) : _dataSource = dataSource,
       _answerDataSource = answerDataSource;

  final MockAssistantDataSource _dataSource;
  final AssistantAnswerDataSource? _answerDataSource;

  @override
  Future<List<AssistantConversation>> getConversations({
    String query = '',
  }) async => (await _dataSource.getConversations(
    query: query,
  )).map((conversation) => conversation.toEntity()).toList(growable: false);

  @override
  Future<AssistantConversation> createConversation() async =>
      (await _dataSource.createConversation()).toEntity();

  @override
  Future<AssistantConversation?> getConversation(String id) async =>
      (await _dataSource.getConversation(id))?.toEntity();

  @override
  Future<AssistantConversation?> openConversation(String id) async =>
      (await _dataSource.openConversation(id))?.toEntity();

  @override
  Future<AssistantConversation?> renameConversation({
    required String id,
    required String title,
  }) async =>
      (await _dataSource.renameConversation(id: id, title: title))?.toEntity();

  @override
  Future<bool> deleteConversation(String id) =>
      _dataSource.deleteConversation(id);

  @override
  Future<void> reportAnswer({
    required String messageId,
    required String reason,
  }) => _dataSource.reportAnswer(messageId: messageId, reason: reason);

  @override
  Future<AssistantMessage> sendMessage({
    required String conversationId,
    required String text,
    List<AssistantMessage> conversationHistory = const [],
  }) async {
    final now = DateTime.now();
    final userMessage = AssistantMessageModel(
      id: now.microsecondsSinceEpoch.toString(),
      text: text,
      role: MessageRole.user,
      createdAt: now,
    );
    final answer = _answerDataSource == null
        ? await _dataSource.createMockAnswer(text)
        : await _answerDataSource.answer(
            text,
            conversationHistory: conversationHistory,
          );
    final assistantMessage = AssistantMessageModel(
      id: '${now.microsecondsSinceEpoch + 1}',
      text: answer.plainText,
      role: MessageRole.assistant,
      createdAt: DateTime.now(),
      answer: answer,
    );
    await _dataSource.saveExchange(
      conversationId: conversationId,
      userMessage: userMessage,
      assistantMessage: assistantMessage,
    );
    return assistantMessage.toEntity();
  }
}
