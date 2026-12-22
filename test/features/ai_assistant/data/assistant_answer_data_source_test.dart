import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mujahid/features/ai_assistant/data/local/mock_assistant_data_source.dart';
import 'package:mujahid/features/ai_assistant/data/remote/assistant_answer_data_source.dart';
import 'package:mujahid/features/ai_assistant/data/repositories/assistant_repository_impl.dart';
import 'package:mujahid/features/ai_assistant/domain/entities/assistant_answer.dart';
import 'package:mujahid/features/ai_assistant/domain/entities/assistant_message.dart';

Map<String, Object?> _response({bool mock = false}) => {
  'segments': [
    {
      'type': 'paragraph',
      'text': 'إجابة مدعومة من الأدلة.',
      'evidenceIds': ['passage-1'],
    },
    {
      'type': 'bullet',
      'text': 'تفصيل إضافي.',
      'evidenceIds': ['passage-1'],
    },
  ],
  'references': [
    {
      'title': 'كتاب موثوق',
      'details': 'الموضع 12',
      'isMock': false,
      'sourceId': 'passage-1',
      'sourceWorkId': 'work-1',
      'sourceEditionId': 'edition-1',
      'quotedText': 'النص المنقول',
      'locator': {'page': 12},
      'surahNumber': 2,
      'ayahNumber': 10,
    },
  ],
  'sourceStatus': 'available',
  'isMock': mock,
  'needsClarification': false,
  'retrievalStatus': 'sufficient',
  'answerStatus': 'answered',
};

void main() {
  test('allows time for the configured backend RAG pipeline', () {
    final source = HttpAssistantAnswerDataSource(
      baseUrl: 'http://localhost:8000',
      client: MockClient((_) async => http.Response('', 500)),
    );

    expect(source.timeout, const Duration(minutes: 7));
  });

  test(
    'posts the question and maps ordered segments and full references',
    () async {
      late http.Request sentRequest;
      final source = HttpAssistantAnswerDataSource(
        baseUrl: 'https://assistant.example/api/',
        tokenProvider: () async => 'firebase-token',
        client: MockClient((request) async {
          sentRequest = request;
          return http.Response.bytes(utf8.encode(jsonEncode(_response())), 200);
        }),
      );

      final answer = await source.answer('  ما معنى الصبر؟  ');

      expect(
        sentRequest.url.toString(),
        'https://assistant.example/api/v1/assistant/answer',
      );
      expect(sentRequest.headers['authorization'], 'Bearer firebase-token');
      expect(jsonDecode(sentRequest.body), {
        'question': 'ما معنى الصبر؟',
        'conversationHistory': <Object>[],
      });
      expect(answer.isMock, isFalse);
      expect(answer.answerStatus, AssistantAnswerStatus.answered);
      expect(answer.retrievalStatus, AssistantRetrievalStatus.sufficient);
      expect(answer.segments.map((segment) => segment.type), [
        AssistantAnswerSegmentType.paragraph,
        AssistantAnswerSegmentType.bullet,
      ]);
      expect(answer.segments.first.evidenceIds, ['passage-1']);
      expect(answer.references.single.sourceId, 'passage-1');
      expect(answer.references.single.locator, {'page': 12});
      expect(answer.references.single.ayahNumber, 10);
    },
  );

  test('sends bounded recent session context with explicit roles', () async {
    late http.Request sentRequest;
    final source = HttpAssistantAnswerDataSource(
      baseUrl: 'http://localhost:8000',
      client: MockClient((request) async {
        sentRequest = request;
        return _jsonResponse(_response(), 200);
      }),
    );
    final history = List.generate(
      10,
      (index) => AssistantMessage(
        id: '$index',
        text: 'message-$index',
        role: index.isEven ? MessageRole.user : MessageRole.assistant,
        createdAt: DateTime.utc(2026),
      ),
    );

    await source.answer('تابع', conversationHistory: history);

    final payload = jsonDecode(sentRequest.body) as Map<String, dynamic>;
    final messages = payload['conversationHistory'] as List<dynamic>;
    expect(messages, hasLength(8));
    expect((messages.first as Map)['text'], 'message-2');
    expect((messages.last as Map)['role'], 'assistant');
    expect(payload['question'], 'تابع');
  });

  test('rejects backend mock responses and malformed contracts', () async {
    final mockSource = HttpAssistantAnswerDataSource(
      baseUrl: 'http://localhost:8000',
      client: MockClient(
        (_) async => _jsonResponse(_response(mock: true), 200),
      ),
    );
    await expectLater(
      mockSource.answer('سؤال واضح'),
      throwsA(isA<AssistantApiException>()),
    );

    final malformedSource = HttpAssistantAnswerDataSource(
      baseUrl: 'http://localhost:8000',
      client: MockClient((_) async => http.Response('{"segments": []}', 200)),
    );
    await expectLater(
      malformedSource.answer('سؤال واضح'),
      throwsA(isA<AssistantApiException>()),
    );

    final mismatchedCitations = _response();
    final references = mismatchedCitations['references']! as List;
    (references.single as Map<String, Object?>)['sourceId'] = 'other-passage';
    final citationSource = HttpAssistantAnswerDataSource(
      baseUrl: 'http://localhost:8000',
      client: MockClient((_) async => _jsonResponse(mismatchedCitations, 200)),
    );
    await expectLater(
      citationSource.answer('سؤال واضح'),
      throwsA(isA<AssistantApiException>()),
    );
  });

  test('maps HTTP error envelopes to safe user facing errors', () async {
    final source = HttpAssistantAnswerDataSource(
      baseUrl: 'http://localhost:8000',
      client: MockClient(
        (_) async => _jsonResponse({
          'error': {'code': 'provider_timeout', 'message': 'internal details'},
        }, 504),
      ),
    );

    await expectLater(
      source.answer('سؤال واضح'),
      throwsA(
        isA<AssistantApiException>()
            .having((error) => error.statusCode, 'statusCode', 504)
            .having((error) => error.code, 'code', 'provider_timeout')
            .having((error) => error.message, 'safe message', contains('تأخر')),
      ),
    );
  });

  test(
    'surfaces connection timeout and invalid input without fallback',
    () async {
      final offline = HttpAssistantAnswerDataSource(
        baseUrl: 'http://localhost:8000',
        timeout: const Duration(milliseconds: 1),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          return _jsonResponse(_response(), 200);
        }),
      );
      await expectLater(
        offline.answer('سؤال واضح'),
        throwsA(isA<AssistantApiException>()),
      );
      await expectLater(
        offline.answer('لا'),
        throwsA(isA<AssistantApiException>()),
      );
    },
  );

  test(
    'rejects a missing backend URL without a local address fallback',
    () async {
      final source = HttpAssistantAnswerDataSource(
        baseUrl: '',
        client: MockClient((_) async => _jsonResponse(_response(), 200)),
      );

      await expectLater(
        source.answer('How are you?'),
        throwsA(isA<AssistantApiException>()),
      );
    },
  );

  test(
    'repository stores the real backend response instead of generating a mock',
    () async {
      final conversationSource = MockAssistantDataSource(
        replyDelay: Duration.zero,
      );
      final conversation = await conversationSource.createConversation();
      final repository = AssistantRepositoryImpl(
        dataSource: conversationSource,
        answerDataSource: _FixedAnswerSource(
          AssistantAnswer(
            segments: const [
              AssistantAnswerSegment(
                type: AssistantAnswerSegmentType.paragraph,
                text: 'الإجابة الفعلية',
                evidenceIds: ['source-real'],
              ),
            ],
            isMock: false,
            sourceStatus: AssistantSourceStatus.available,
            answerStatus: AssistantAnswerStatus.answered,
            retrievalStatus: AssistantRetrievalStatus.sufficient,
          ),
        ),
      );

      final message = await repository.sendMessage(
        conversationId: conversation.id,
        text: 'سؤال للاختبار',
      );

      expect(message.answer?.isMock, isFalse);
      expect(message.text, 'الإجابة الفعلية');
      expect(
        (await repository.getConversation(conversation.id))!.messages,
        hasLength(2),
      );
    },
  );
}

class _FixedAnswerSource implements AssistantAnswerDataSource {
  const _FixedAnswerSource(this.value);
  final AssistantAnswer value;

  @override
  Future<AssistantAnswer> answer(
    String question, {
    List<AssistantMessage> conversationHistory = const [],
  }) async => value;
}

http.Response _jsonResponse(Object? value, int statusCode) =>
    http.Response.bytes(utf8.encode(jsonEncode(value)), statusCode);
