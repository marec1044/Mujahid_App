import '../entities/assistant_conversation.dart';
import '../entities/assistant_message.dart';

abstract interface class AssistantRepository {
  Future<List<AssistantConversation>> getConversations({String query = ''});

  Future<AssistantConversation> createConversation();

  Future<AssistantConversation?> getConversation(String id);

  Future<AssistantConversation?> openConversation(String id);

  Future<AssistantConversation?> renameConversation({
    required String id,
    required String title,
  });

  Future<bool> deleteConversation(String id);

  Future<void> reportAnswer({
    required String messageId,
    required String reason,
  });

  Future<AssistantMessage> sendMessage({
    required String conversationId,
    required String text,
    List<AssistantMessage> conversationHistory = const [],
  });
}
