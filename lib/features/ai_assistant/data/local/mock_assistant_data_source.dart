import '../../domain/entities/assistant_answer.dart';
import '../models/assistant_conversation_model.dart';
import '../models/assistant_message_model.dart';

enum MockAssistantOperation {
  loadHistory,
  openConversation,
  createConversation,
  sendMessage,
  renameConversation,
  deleteConversation,
  reportAnswer,
}

/// One-shot failures make loading, retry, and error states deterministic in tests.
class MockAssistantFailureController {
  final Map<MockAssistantOperation, int> _pending = {};

  void failNext(MockAssistantOperation operation) {
    _pending.update(operation, (count) => count + 1, ifAbsent: () => 1);
  }

  void throwIfScheduled(MockAssistantOperation operation) {
    final count = _pending[operation] ?? 0;
    if (count == 0) return;
    if (count == 1) {
      _pending.remove(operation);
    } else {
      _pending[operation] = count - 1;
    }
    throw StateError('Simulated $operation failure');
  }
}

class MockAssistantDataSource {
  static int _idSequence = 0;
  MockAssistantDataSource({
    MockAssistantFailureController? failureController,
    this.replyDelay = const Duration(milliseconds: 850),
  }) : failureController =
           failureController ?? MockAssistantFailureController();

  final MockAssistantFailureController failureController;
  final Duration replyDelay;
  final List<AssistantConversationModel> _conversations = [];
  final Map<String, String> reports = {};

  Future<void> reportAnswer({
    required String messageId,
    required String reason,
  }) async {
    failureController.throwIfScheduled(MockAssistantOperation.reportAnswer);
    reports[messageId] = reason;
  }

  Future<List<AssistantConversationModel>> getConversations({
    String query = '',
  }) async {
    failureController.throwIfScheduled(MockAssistantOperation.loadHistory);
    final normalizedQuery = query.trim().toLowerCase();
    final result = _conversations.where((conversation) {
      if (normalizedQuery.isEmpty) return true;
      return conversation.title.toLowerCase().contains(normalizedQuery) ||
          conversation.messages.any(
            (message) => message.text.toLowerCase().contains(normalizedQuery),
          );
    }).toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return List.unmodifiable(result);
  }

  Future<AssistantConversationModel> createConversation() async {
    failureController.throwIfScheduled(
      MockAssistantOperation.createConversation,
    );
    final now = DateTime.now();
    final conversation = AssistantConversationModel(
      id: '${now.microsecondsSinceEpoch}-${_idSequence++}',
      title: 'محادثة جديدة',
      messages: const [],
      updatedAt: now,
    );
    _conversations.add(conversation);
    return conversation;
  }

  Future<AssistantConversationModel?> getConversation(String id) async {
    for (final conversation in _conversations) {
      if (conversation.id == id) return conversation;
    }
    return null;
  }

  Future<AssistantConversationModel?> openConversation(String id) async {
    failureController.throwIfScheduled(MockAssistantOperation.openConversation);
    return getConversation(id);
  }

  Future<AssistantConversationModel?> renameConversation({
    required String id,
    required String title,
  }) async {
    failureController.throwIfScheduled(
      MockAssistantOperation.renameConversation,
    );
    final index = _conversations.indexWhere((item) => item.id == id);
    if (index < 0) return null;
    final current = _conversations[index];
    final updated = AssistantConversationModel(
      id: current.id,
      title: title.trim(),
      messages: current.messages,
      updatedAt: DateTime.now(),
    );
    _conversations[index] = updated;
    return updated;
  }

  Future<bool> deleteConversation(String id) async {
    failureController.throwIfScheduled(
      MockAssistantOperation.deleteConversation,
    );
    final before = _conversations.length;
    final messageIds = _conversations
        .where((conversation) => conversation.id == id)
        .expand((conversation) => conversation.messages)
        .map((message) => message.id)
        .toSet();
    _conversations.removeWhere((item) => item.id == id);
    reports.removeWhere((messageId, _) => messageIds.contains(messageId));
    return _conversations.length != before;
  }

  Future<AssistantAnswer> createMockAnswer(String question) async {
    failureController.throwIfScheduled(MockAssistantOperation.sendMessage);
    await Future<void>.delayed(replyDelay);
    final normalized = question.trim().toLowerCase();

    if (normalized.length <= 2 || normalized == '؟' || normalized == '؟؟') {
      return _answer([
        const AssistantAnswerSegment(
          type: AssistantAnswerSegmentType.heading,
          text: 'هل توضح سؤالك أكثر؟',
        ),
        const AssistantAnswerSegment(
          type: AssistantAnswerSegmentType.paragraph,
          text:
              'أرسل الموضوع أو الآية أو الحديث الذي تقصده لأتمكن من مساعدتك بشكل أوضح.',
        ),
      ], needsClarification: true);
    }

    if (normalized == 'ما الأعمال الصالحة؟' || normalized == 'كيف أهدأ عند القلق؟') {
      return const AssistantAnswer(
        segments: [
          AssistantAnswerSegment(
            type: AssistantAnswerSegmentType.heading,
            text: 'نموذج عرض للمعاينة',
          ),
          AssistantAnswerSegment(
            type: AssistantAnswerSegmentType.paragraph,
            text: 'هذا نموذج واجهة فقط لا يمثل فتوى أو معلومة دينية موثقة.',
          ),
          AssistantAnswerSegment(
            type: AssistantAnswerSegmentType.quranVerse,
            text: '[موضع نص آية للعرض — ليس اقتباسًا حقيقيًا]',
          ),
          AssistantAnswerSegment(
            type: AssistantAnswerSegmentType.hadith,
            text: '[موضع نص حديث للعرض — ليس اقتباسًا حقيقيًا]',
          ),
          AssistantAnswerSegment(
            type: AssistantAnswerSegmentType.explanation,
            text: 'يظهر الشرح في هذا الموضع ضمن الإجابة المنظمة.',
          ),
          AssistantAnswerSegment(
            type: AssistantAnswerSegmentType.bullet,
            text: 'عنصر قائمة توضيحي.',
          ),
        ],
        references: [
          AssistantAnswerReference(
            title: '\u{645}\u{635}\u{62f}\u{631} \u{644}\u{644}\u{639}\u{631}\u{636} \u{661} \u{2014} \u{63a}\u{64a}\u{631} \u{645}\u{648}\u{62b}\u{642}',
            details: '\u{628}\u{64a}\u{627}\u{646}\u{627}\u{62a} \u{648}\u{627}\u{62c}\u{647}\u{629} \u{62a}\u{648}\u{636}\u{64a}\u{62d}\u{64a}\u{629} \u{641}\u{642}\u{637}\u{60c} \u{648}\u{644}\u{627} \u{62a}\u{634}\u{64a}\u{631} \u{625}\u{644}\u{649} \u{645}\u{635}\u{62f}\u{631} \u{62d}\u{642}\u{64a}\u{642}\u{64a}.',
          ),
          AssistantAnswerReference(
            title: '\u{645}\u{635}\u{62f}\u{631} \u{644}\u{644}\u{639}\u{631}\u{636} \u{662} \u{2014} \u{63a}\u{64a}\u{631} \u{645}\u{648}\u{62b}\u{642}',
            details: '\u{628}\u{64a}\u{627}\u{646}\u{627}\u{62a} \u{648}\u{627}\u{62c}\u{647}\u{629} \u{62a}\u{648}\u{636}\u{64a}\u{62d}\u{64a}\u{629} \u{641}\u{642}\u{637}\u{60c} \u{648}\u{644}\u{627} \u{62a}\u{634}\u{64a}\u{631} \u{625}\u{644}\u{649} \u{645}\u{635}\u{62f}\u{631} \u{62d}\u{642}\u{64a}\u{642}\u{64a}.',
          ),
        ],
        sourceStatus: AssistantSourceStatus.available,
      );
    }

    if (normalized.contains('إجابة طويلة') ||
        normalized.contains('اجابة طويلة')) {
      return _answer([
        const AssistantAnswerSegment(
          type: AssistantAnswerSegmentType.heading,
          text: 'نموذج إجابة طويلة',
        ),
        for (var index = 1; index <= 12; index++)
          AssistantAnswerSegment(
            type: index == 4 || index == 9
                ? AssistantAnswerSegmentType.bullet
                : AssistantAnswerSegmentType.paragraph,
            text:
                'فقرة توضيحية رقم $index لا تتضمن حكمًا أو معلومة دينية موثقة، وتُستخدم لاختبار التفاف النص والتمرير داخل المحادثة.',
          ),
      ]);
    }

    if (normalized.contains('حديث') ||
        normalized.contains('صحّة') ||
        normalized.contains('صحة')) {
      return _answer([
        const AssistantAnswerSegment(
          type: AssistantAnswerSegmentType.paragraph,
          text:
              'لا أستطيع التحقق من صحة الحديث أو نسبته إلى مصدر موثوق في هذه المعاينة. أرسل النص كاملًا أو مرجعًا تريد مراجعته.',
        ),
      ]);
    }
    if (normalized.contains('آية') || normalized.contains('تفسير')) {
      return _answer([
        const AssistantAnswerSegment(
          type: AssistantAnswerSegmentType.paragraph,
          text:
              'أرسل نص الآية أو اسم السورة ورقم الآية. لا تتوفر في هذه المعاينة مراجع تفسير موثقة يمكن الاستشهاد بها.',
        ),
      ]);
    }
    if (normalized.contains('قلق') || normalized.contains('تفكير')) {
      return _answer([
        const AssistantAnswerSegment(
          type: AssistantAnswerSegmentType.paragraph,
          text:
              'جرّب أن تتوقف لحظة، وتأخذ نفسًا هادئًا، ثم تختار خطوة صغيرة يمكنك فعلها الآن. إذا كان القلق شديدًا أو مستمرًا، فتحدّث مع شخص تثق به أو مختص.',
        ),
      ]);
    }
    if (normalized.contains('ذكر') || normalized.contains('أذكار')) {
      return _answer([
        const AssistantAnswerSegment(
          type: AssistantAnswerSegmentType.paragraph,
          text:
              'لا تتوفر في هذه المعاينة نصوص أذكار موثقة أو إحالات لمصادر. تحقّق من مصدر معتمد قبل نسبة أي نص.',
        ),
      ]);
    }
    return _answer([
      const AssistantAnswerSegment(
        type: AssistantAnswerSegmentType.paragraph,
        text:
            'شكرًا لسؤالك. لا تتوفر في هذه المعاينة خدمة ذكاء اصطناعي أو مصادر موثقة للإجابة عنه.',
      ),
    ]);
  }

  Future<AssistantConversationModel> saveExchange({
    required String conversationId,
    required AssistantMessageModel userMessage,
    required AssistantMessageModel assistantMessage,
  }) async {
    final index = _conversations.indexWhere(
      (item) => item.id == conversationId,
    );
    if (index < 0) throw StateError('Conversation not found');

    final current = _conversations[index];
    final title = current.messages.isEmpty
        ? _shortTitle(userMessage.text)
        : current.title;
    final updated = AssistantConversationModel(
      id: current.id,
      title: title,
      messages: [...current.messages, userMessage, assistantMessage],
      updatedAt: assistantMessage.createdAt,
    );
    _conversations[index] = updated;
    return updated;
  }

  AssistantAnswer _answer(
    List<AssistantAnswerSegment> segments, {
    bool needsClarification = false,
  }) => AssistantAnswer(
    segments: segments,
    sourceStatus: AssistantSourceStatus.unavailable,
    isMock: true,
    needsClarification: needsClarification,
  );

  String _shortTitle(String text) =>
      text.length <= 34 ? text : '${text.substring(0, 34)}…';
}
