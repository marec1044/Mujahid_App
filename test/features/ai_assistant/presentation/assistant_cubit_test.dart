import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/ai_assistant/data/local/mock_assistant_data_source.dart';
import 'package:mujahid/features/ai_assistant/data/remote/assistant_answer_data_source.dart';
import 'package:mujahid/features/ai_assistant/data/repositories/assistant_repository_impl.dart';
import 'package:mujahid/features/ai_assistant/domain/entities/assistant_answer.dart';
import 'package:mujahid/features/ai_assistant/domain/entities/assistant_message.dart';
import 'package:mujahid/features/ai_assistant/domain/use_cases/create_assistant_conversation.dart';
import 'package:mujahid/features/ai_assistant/domain/use_cases/delete_assistant_conversation.dart';
import 'package:mujahid/features/ai_assistant/domain/use_cases/get_assistant_conversation.dart';
import 'package:mujahid/features/ai_assistant/domain/use_cases/get_assistant_conversations.dart';
import 'package:mujahid/features/ai_assistant/domain/use_cases/rename_assistant_conversation.dart';
import 'package:mujahid/features/ai_assistant/domain/use_cases/report_assistant_answer.dart';
import 'package:mujahid/features/ai_assistant/domain/use_cases/search_assistant_conversations.dart';
import 'package:mujahid/features/ai_assistant/domain/use_cases/send_assistant_message.dart';
import 'package:mujahid/features/ai_assistant/presentation/state/assistant_cubit.dart';

AssistantCubit _createCubit(
  MockAssistantDataSource source, {
  AssistantAnswerDataSource? answerDataSource,
}) {
  final repository = AssistantRepositoryImpl(
    dataSource: source,
    answerDataSource: answerDataSource,
  );
  return AssistantCubit(
    getConversations: GetAssistantConversations(repository),
    searchConversations: SearchAssistantConversations(repository),
    getConversation: GetAssistantConversation(repository),
    createConversation: CreateAssistantConversation(repository),
    renameConversation: RenameAssistantConversation(repository),
    deleteConversation: DeleteAssistantConversation(repository),
    reportAnswer: ReportAssistantAnswer(repository),
    sendMessage: SendAssistantMessage(repository),
  );
}

void main() {
  test('sends, resumes, reports, renames, searches, and deletes', () async {
    final source = MockAssistantDataSource(replyDelay: Duration.zero);
    final cubit = _createCubit(source);
    addTearDown(cubit.close);
    await cubit.loadConversations();

    await cubit.send('سؤالي الأول عن القلق');
    final id = cubit.state.currentConversation!.id;
    final assistantMessage = cubit.state.messages.last;
    expect(cubit.state.messages, hasLength(2));
    expect(cubit.state.status, AssistantStatus.ready);
    expect(assistantMessage.answer?.isMock, isTrue);

    cubit.startNewConversation();
    await cubit.openConversation(id);
    expect(cubit.state.currentConversation?.id, id);
    expect(cubit.state.messages, hasLength(2));
    expect(
      await cubit.reportAnswer(
        messageId: assistantMessage.id,
        reason: 'معلومة غير دقيقة',
      ),
      isTrue,
    );
    expect(cubit.state.reportReasons[assistantMessage.id], 'معلومة غير دقيقة');

    await cubit.send('متابعة المحادثة');
    expect(cubit.state.messages, hasLength(4));
    expect(await cubit.rename(id, 'عنوان محدّث'), isTrue);
    await cubit.searchHistory('متابعة المحادثة');
    expect(cubit.state.visibleConversations.single.id, id);
    expect(await cubit.delete(id), isTrue);
    expect(cubit.state.conversations, isEmpty);
    expect(cubit.state.currentConversation, isNull);
    expect(cubit.state.visibleConversations, isEmpty);
  });

  test('shows a mock failure, then retries the pending send once', () async {
    final failures = MockAssistantFailureController()
      ..failNext(MockAssistantOperation.sendMessage);
    final source = MockAssistantDataSource(
      failureController: failures,
      replyDelay: Duration.zero,
    );
    final cubit = _createCubit(source);
    addTearDown(cubit.close);
    await cubit.loadConversations();

    await cubit.send('سؤال واضح عن الصلاة');
    expect(cubit.state.status, AssistantStatus.failure);
    expect(cubit.state.pendingMessage, 'سؤال واضح عن الصلاة');

    await cubit.retry();
    expect(cubit.state.status, AssistantStatus.ready);
    expect(
      cubit.state.messages.where((message) => message.isFromUser),
      hasLength(1),
    );
    expect(
      cubit.state.messages.where((message) => !message.isFromUser),
      hasLength(1),
    );
  });

  test(
    'shows the safe backend connection error in the existing failure state',
    () async {
      final cubit = _createCubit(
        MockAssistantDataSource(replyDelay: Duration.zero),
        answerDataSource: _FailingAnswerSource(),
      );
      addTearDown(cubit.close);

      await cubit.send('سؤال واضح عن الصبر');

      expect(cubit.state.status, AssistantStatus.failure);
      expect(cubit.state.errorMessage, 'تعذر الاتصال بخدمة المساعد.');
    },
  );

  test('history loading failure is recoverable', () async {
    final failures = MockAssistantFailureController()
      ..failNext(MockAssistantOperation.loadHistory);
    final source = MockAssistantDataSource(failureController: failures);
    final cubit = _createCubit(source);
    addTearDown(cubit.close);

    await cubit.loadConversations();
    expect(cubit.state.historyError, isNotNull);
    expect(cubit.state.isLoadingHistory, isFalse);
    await cubit.retry();
    expect(cubit.state.historyError, isNull);
    expect(cubit.state.isLoadingHistory, isFalse);
  });

  test('rename and delete failures can retry the exact operation', () async {
    final failures = MockAssistantFailureController();
    final source = MockAssistantDataSource(
      failureController: failures,
      replyDelay: Duration.zero,
    );
    final cubit = _createCubit(source);
    addTearDown(cubit.close);
    await cubit.send('محادثة لإدارة السجل');
    final id = cubit.state.currentConversation!.id;

    failures.failNext(MockAssistantOperation.renameConversation);
    expect(await cubit.rename(id, 'اسم جديد'), isFalse);
    await cubit.retryHistory();
    expect(cubit.state.conversations.single.title, 'اسم جديد');

    failures.failNext(MockAssistantOperation.deleteConversation);
    expect(await cubit.delete(id), isFalse);
    await cubit.retryHistory();
    expect(cubit.state.conversations, isEmpty);
    expect(cubit.state.currentConversation, isNull);
  });

  test('conversation creation and opening failures can be retried', () async {
    final failures = MockAssistantFailureController()
      ..failNext(MockAssistantOperation.createConversation);
    final source = MockAssistantDataSource(
      failureController: failures,
      replyDelay: Duration.zero,
    );
    final cubit = _createCubit(source);
    addTearDown(cubit.close);
    await cubit.loadConversations();

    await cubit.send('ابدأ محادثة جديدة');
    expect(cubit.state.status, AssistantStatus.failure);
    expect(cubit.state.currentConversation, isNull);
    await cubit.retry();
    expect(cubit.state.status, AssistantStatus.ready);
    expect(cubit.state.messages, hasLength(2));

    final id = cubit.state.currentConversation!.id;
    cubit.startNewConversation();
    failures.failNext(MockAssistantOperation.openConversation);
    await cubit.openConversation(id);
    expect(cubit.state.status, AssistantStatus.failure);
    await cubit.retry();
    expect(cubit.state.currentConversation?.id, id);
    expect(cubit.state.status, AssistantStatus.ready);
  });
}

class _FailingAnswerSource implements AssistantAnswerDataSource {
  @override
  Future<AssistantAnswer> answer(
    String question, {
    List<AssistantMessage> conversationHistory = const [],
  }) async {
    throw const AssistantApiException('تعذر الاتصال بخدمة المساعد.');
  }
}
