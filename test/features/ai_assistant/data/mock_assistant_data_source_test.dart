import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/ai_assistant/data/local/mock_assistant_data_source.dart';
import 'package:mujahid/features/ai_assistant/data/models/assistant_message_model.dart';
import 'package:mujahid/features/ai_assistant/data/repositories/assistant_repository_impl.dart';
import 'package:mujahid/features/ai_assistant/domain/entities/assistant_answer.dart';
import 'package:mujahid/features/ai_assistant/domain/entities/assistant_message.dart';

void main() {
  test(
    'searches title and message content, then renames and deletes',
    () async {
      final source = MockAssistantDataSource(replyDelay: Duration.zero);
      final conversation = await source.createConversation();
      final now = DateTime.now();
      await source.saveExchange(
        conversationId: conversation.id,
        userMessage: AssistantMessageModel(
          id: 'user-1',
          text: 'سؤال عن معنى الصبر',
          role: MessageRole.user,
          createdAt: now,
        ),
        assistantMessage: AssistantMessageModel(
          id: 'assistant-1',
          text: 'إجابة تجريبية عن الصبر',
          role: MessageRole.assistant,
          createdAt: now,
        ),
      );

      expect(
        (await source.getConversations(query: 'سؤال عن')).single.id,
        conversation.id,
      );
      expect(
        (await source.getConversations(query: 'إجابة تجريبية')).single.id,
        conversation.id,
      );
      expect(
        (await source.renameConversation(
          id: conversation.id,
          title: '  عنوان جديد  ',
        ))?.title,
        'عنوان جديد',
      );
      expect(
        (await source.getConversations(query: 'عنوان جديد')).single.id,
        conversation.id,
      );
      expect(await source.deleteConversation(conversation.id), isTrue);
      expect(await source.getConversations(), isEmpty);
    },
  );

  test(
    'provides explicit structured mock fixtures without trusted references',
    () async {
      final source = MockAssistantDataSource(replyDelay: Duration.zero);
      final structured = await source.createMockAnswer('ما الأعمال الصالحة؟');

      expect(structured.isMock, isTrue);
      expect(
        structured.segments.map((segment) => segment.type),
        containsAll([
          AssistantAnswerSegmentType.heading,
          AssistantAnswerSegmentType.quranVerse,
          AssistantAnswerSegmentType.hadith,
          AssistantAnswerSegmentType.explanation,
          AssistantAnswerSegmentType.bullet,
        ]),
      );
      expect(structured.references, hasLength(2));
      expect(
        structured.references.every((reference) => reference.isMock),
        isTrue,
      );

      final ordinary = await source.createMockAnswer('كيف أبدأ؟');
      expect(ordinary.sourceStatus, AssistantSourceStatus.unavailable);
      expect(ordinary.references, isEmpty);
    },
  );

  test('simulated send failures are one-shot and retryable', () async {
    final failures = MockAssistantFailureController()
      ..failNext(MockAssistantOperation.sendMessage);
    final source = MockAssistantDataSource(
      failureController: failures,
      replyDelay: Duration.zero,
    );

    await expectLater(
      source.createMockAnswer('سؤال طويل بما يكفي'),
      throwsStateError,
    );
    expect(
      (await source.createMockAnswer('سؤال طويل بما يكفي')).isMock,
      isTrue,
    );
  });

  test(
    'history sorts by latest update and feedback stays in Mock memory',
    () async {
      final source = MockAssistantDataSource(replyDelay: Duration.zero);
      final older = await source.createConversation();
      final oldDate = DateTime(2020);
      await source.saveExchange(
        conversationId: older.id,
        userMessage: AssistantMessageModel(
          id: 'older-user',
          text: 'سؤال سابق',
          role: MessageRole.user,
          createdAt: oldDate,
        ),
        assistantMessage: AssistantMessageModel(
          id: 'older-assistant',
          text: 'رد سابق',
          role: MessageRole.assistant,
          createdAt: oldDate,
        ),
      );
      final newer = await source.createConversation();
      expect((await source.getConversations()).first.id, newer.id);
      await source.reportAnswer(
        messageId: 'older-assistant',
        reason: 'مصدر أو توثيق غير كافٍ',
      );
      expect(source.reports['older-assistant'], 'مصدر أو توثيق غير كافٍ');
    },
  );

  test(
    'history query can return a long list without truncating results',
    () async {
      final source = MockAssistantDataSource(replyDelay: Duration.zero);
      for (var index = 0; index < 40; index++) {
        final conversation = await source.createConversation();
        await source.renameConversation(
          id: conversation.id,
          title: 'محادثة $index',
        );
      }

      expect(await source.getConversations(), hasLength(40));
    },
  );

  test('repository maps and executes the Mock conversation contract', () async {
    final source = MockAssistantDataSource(replyDelay: Duration.zero);
    final repository = AssistantRepositoryImpl(dataSource: source);
    final conversation = await repository.createConversation();
    final reply = await repository.sendMessage(
      conversationId: conversation.id,
      text: 'مثال منسق',
    );
    final loaded = await repository.getConversation(conversation.id);

    expect(reply.answer?.isMock, isTrue);
    expect(loaded?.messages, hasLength(2));
    expect(
      (await repository.getConversations(query: 'مثال منسق')).single.id,
      conversation.id,
    );
    expect(
      (await repository.renameConversation(
        id: conversation.id,
        title: 'عنوان من المستودع',
      ))?.title,
      'عنوان من المستودع',
    );
    await repository.reportAnswer(
      messageId: reply.id,
      reason: 'معلومة غير دقيقة',
    );
    expect(source.reports[reply.id], 'معلومة غير دقيقة');
    expect(await repository.deleteConversation(conversation.id), isTrue);
  });
}
