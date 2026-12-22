import 'package:firebase_auth/firebase_auth.dart';

import '../data/local/mock_assistant_data_source.dart';
import '../data/repositories/assistant_repository_impl.dart';
import '../data/remote/assistant_answer_data_source.dart';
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
    AssistantAnswerDataSource? answerDataSource,
    AssistantTokenProvider? tokenProvider,
  }) {
    final resolvedRepository =
        repository ??
        AssistantRepositoryImpl(
          dataSource: dataSource ?? MockAssistantDataSource(),
          answerDataSource:
              answerDataSource ??
              HttpAssistantAnswerDataSource(
                baseUrl: _assistantBackendBaseUrl,
                tokenProvider: tokenProvider ?? _firebaseIdToken,
              ),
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

Future<String?> _firebaseIdToken() async =>
    FirebaseAuth.instance.currentUser?.getIdToken();

const _configuredAssistantBackendUrl = String.fromEnvironment(
  'ASSISTANT_API_BASE_URL',
);

String get _assistantBackendBaseUrl {
  return _configuredAssistantBackendUrl.trim();
}
