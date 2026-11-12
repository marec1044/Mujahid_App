import '../data/local/mock_assistant_data_source.dart';
import '../data/repositories/assistant_repository_impl.dart';
import '../domain/repositories/assistant_repository.dart';
import '../domain/use_cases/create_assistant_conversation.dart';
import '../domain/use_cases/delete_assistant_conversation.dart';
import '../domain/use_cases/get_assistant_conversation.dart';
import '../domain/use_cases/get_assistant_conversations.dart';
import '../domain/use_cases/rename_assistant_conversation.dart';
import '../domain/use_cases/report_assistant_answer.dart';
import '../domain/use_cases/search_assistant_conversations.dart';
import '../domain/use_cases/send_assistant_message.dart';
import '../presentation/state/assistant_cubit.dart';

/// Feature composition point: a different repository can be injected later
/// without changing the presentation widgets or their conversation logic.
abstract final class AssistantChatCubitFactory {
  static AssistantCubit create({
    AssistantRepository? repository,
    MockAssistantDataSource? dataSource,
  }) {
    final resolvedRepository =
        repository ??
        AssistantRepositoryImpl(
          dataSource: dataSource ?? MockAssistantDataSource(),
        );
    return AssistantCubit(
      getConversations: GetAssistantConversations(resolvedRepository),
      searchConversations: SearchAssistantConversations(resolvedRepository),
      getConversation: GetAssistantConversation(resolvedRepository),
      createConversation: CreateAssistantConversation(resolvedRepository),
      renameConversation: RenameAssistantConversation(resolvedRepository),
      deleteConversation: DeleteAssistantConversation(resolvedRepository),
      reportAnswer: ReportAssistantAnswer(resolvedRepository),
      sendMessage: SendAssistantMessage(resolvedRepository),
    );
  }
}
