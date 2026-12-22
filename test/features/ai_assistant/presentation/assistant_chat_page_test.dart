import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/app/theme/dark_theme.dart';
import 'package:mujahid/app/theme/light_theme.dart';
import 'package:mujahid/features/ai_assistant/data/local/mock_assistant_data_source.dart';
import 'package:mujahid/features/ai_assistant/data/remote/assistant_answer_data_source.dart';
import 'package:mujahid/features/ai_assistant/domain/entities/assistant_answer.dart';
import 'package:mujahid/features/ai_assistant/di/assistant_chat_cubit_factory.dart';
import 'package:mujahid/features/ai_assistant/domain/entities/assistant_message.dart';
import 'package:mujahid/features/ai_assistant/presentation/pages/assistant_chat_page.dart';
import 'package:mujahid/features/ai_assistant/presentation/widgets/assistant_message_bubble.dart';
import 'package:mujahid/features/ai_assistant/presentation/widgets/assistant_suggestion_chip.dart';
import 'package:mujahid/features/ai_assistant/presentation/widgets/assistant_welcome_panel.dart';
import 'package:mujahid/features/ai_assistant/presentation/utils/assistant_arabic_datetime.dart';
import 'package:mujahid/shared/widgets/mujahid_bottom_navigation_bar.dart';

void main() {
  test('formats conversation timestamps with Arabic date and digits', () {
    expect(
      formatAssistantArabicDateTime(DateTime(2026, 11, 12, 16, 5)),
      '١٢ نوفمبر ٢٠٢٦ • ٤:٠٥ م',
    );
  });

  Future<GoRouter> pumpAssistant(
    WidgetTester tester, {
    required Size size,
    ThemeMode themeMode = ThemeMode.light,
    MockAssistantDataSource? dataSource,
    double textScale = 1,
  }) async {
    final resolvedDataSource = dataSource ?? MockAssistantDataSource();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final router = GoRouter(
      initialLocation: AppRoutes.aiAssistant,
      routes: [
        GoRoute(
          path: AppRoutes.home,
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('Home destination'))),
        ),
        GoRoute(
          path: AppRoutes.aiAssistant,
          builder: (_, _) => AssistantChatPage(
            cubitFactory: () => AssistantChatCubitFactory.create(
              dataSource: resolvedDataSource,
              answerDataSource: _MockAssistantAnswerDataSource(
                resolvedDataSource,
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: LightTheme.data,
        darkTheme: DarkTheme.data,
        themeMode: themeMode,
        locale: const Locale('ar', 'EG'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: true,
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('shows suggestions and no bottom navigation on a phone', (
    tester,
  ) async {
    await pumpAssistant(tester, size: const Size(393, 852));

    expect(find.byType(AssistantSuggestionChip), findsNWidgets(4));
    expect(find.byType(BottomNavigationBar), findsNothing);
    expect(find.byType(MujahidBottomNavigationBar), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AssistantWelcomePanel),
        matching: find.byType(Image),
      ),
      findsNothing,
    );
    for (final chip in tester.widgetList<AssistantSuggestionChip>(
      find.byType(AssistantSuggestionChip),
    )) {
      expect(chip.label.trim(), isNotEmpty);
      expect(find.text(chip.label), findsOneWidget);
      expect(
        find.descendant(of: find.byWidget(chip), matching: find.byType(Icon)),
        findsNothing,
      );
    }
    expect(find.textContaining('تجريبية'), findsNothing);
    expect(find.text('Home destination'), findsNothing);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(TextField)).height, 48);

    final viewport = tester.getRect(find.byType(SingleChildScrollView).first);
    for (final chip in tester.widgetList<AssistantSuggestionChip>(
      find.byType(AssistantSuggestionChip),
    )) {
      final rect = tester.getRect(find.byWidget(chip));
      expect(rect.top, greaterThanOrEqualTo(viewport.top));
      expect(rect.bottom, lessThanOrEqualTo(viewport.bottom));
    }
  });

  testWidgets('fits a compact screen without a render overflow', (
    tester,
  ) async {
    await pumpAssistant(tester, size: const Size(320, 600));

    expect(find.byType(AssistantSuggestionChip), findsNWidgets(4));
    final viewport = tester.getRect(find.byType(SingleChildScrollView).first);
    for (final chip in tester.widgetList<AssistantSuggestionChip>(
      find.byType(AssistantSuggestionChip),
    )) {
      final rect = tester.getRect(find.byWidget(chip));
      expect(rect.top, greaterThanOrEqualTo(viewport.top));
      expect(rect.bottom, lessThanOrEqualTo(viewport.bottom));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('uses the app dark theme without a render overflow', (
    tester,
  ) async {
    await pumpAssistant(
      tester,
      size: const Size(393, 852),
      themeMode: ThemeMode.dark,
    );

    expect(
      Theme.of(tester.element(find.byType(AssistantChatPage))).brightness,
      Brightness.dark,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('back arrow navigates to the home route', (tester) async {
    await pumpAssistant(tester, size: const Size(393, 852));

    final backButton = find.byIcon(Icons.arrow_back_rounded);
    expect(backButton, findsOneWidget);
    expect(tester.getRect(backButton).center.dx, greaterThan(196));
    expect(find.textContaining('مساعد مجاهد'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AssistantWelcomePanel),
        matching: find.byType(Image),
      ),
      findsNothing,
    );
    await tester.tap(backButton);
    await tester.pumpAndSettle();

    expect(find.text('Home destination'), findsOneWidget);
  });

  testWidgets(
    'RTL header keeps back on the right and chat actions on the left',
    (tester) async {
      await pumpAssistant(tester, size: const Size(393, 852));

      final back = tester.getRect(find.byTooltip('العودة إلى الرئيسية'));
      final newConversation = tester.getRect(find.byTooltip('محادثة جديدة'));
      final history = tester.getRect(find.byTooltip('سجل المحادثات'));
      expect(back.center.dx, greaterThan(newConversation.center.dx));
      expect(newConversation.center.dx, greaterThan(history.center.dx));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('history button opens the conversation history', (tester) async {
    await pumpAssistant(tester, size: const Size(393, 852));

    await tester.tap(find.byIcon(Icons.history_rounded));
    await tester.pumpAndSettle();

    expect(find.text('سجل المحادثات'), findsOneWidget);
    expect(find.text('ستظهر محادثاتك هنا أثناء هذه الجلسة.'), findsOneWidget);
  });

  testWidgets('history searches message content, renames, and deletes', (
    tester,
  ) async {
    final source = MockAssistantDataSource(replyDelay: Duration.zero);
    await pumpAssistant(tester, size: const Size(393, 852), dataSource: source);

    await tester.enterText(find.byType(TextField).first, 'محتوى قابل للبحث');
    await tester.pump();
    await tester.tap(find.byTooltip('إرسال الرسالة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.history_rounded));
    await tester.pumpAndSettle();
    final search = find.byType(TextField).last;
    await tester.enterText(search, 'قابل للبحث');
    await tester.pumpAndSettle();
    expect(find.text('محتوى قابل للبحث'), findsWidgets);
    await tester.enterText(search, 'بحث لا يطابق شيئًا');
    await tester.pumpAndSettle();
    expect(find.text('لا توجد محادثات تطابق البحث.'), findsOneWidget);
    await tester.enterText(search, 'قابل للبحث');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('إجراءات المحادثة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إعادة التسمية'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'عنوان جديد');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('عنوان جديد'), findsOneWidget);

    await tester.tap(find.byTooltip('إجراءات المحادثة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف المحادثة'));
    await tester.pumpAndSettle();
    expect(find.text('حذف المحادثة؟'), findsOneWidget);
    await tester.tap(find.text('حذف').last);
    await tester.pumpAndSettle();
    expect(find.text('لا توجد محادثات تطابق البحث.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('plus starts a new conversation', (tester) async {
    await pumpAssistant(tester, size: const Size(393, 852));

    await tester.enterText(find.byType(TextField), 'كيف أبدأ؟');
    await tester.pump();
    await tester.tap(find.byTooltip('إرسال الرسالة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();
    expect(find.text('كيف أبدأ؟'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(AssistantSuggestionChip), findsNWidgets(4));
  });

  testWidgets('sends a message and renders its mock reply', (tester) async {
    await pumpAssistant(tester, size: const Size(393, 852));
    final userTimestamp = formatAssistantArabicTime(DateTime.now());

    await tester.enterText(find.byType(TextField), 'كيف أبدأ؟');
    await tester.pump();
    await tester.tap(find.byTooltip('إرسال الرسالة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();
    final assistantTimestamp = formatAssistantArabicTime(DateTime.now());

    expect(find.text('كيف أبدأ؟'), findsOneWidget);
    expect(find.textContaining('لا تتوفر في هذه المعاينة'), findsOneWidget);
    expect(find.textContaining('تجريبية'), findsNothing);
    expect(find.text(userTimestamp), findsWidgets);
    expect(find.text(assistantTimestamp), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('active conversation uses dark surfaces and source actions', (
    tester,
  ) async {
    await pumpAssistant(
      tester,
      size: const Size(393, 852),
      themeMode: ThemeMode.dark,
    );

    await tester.enterText(find.byType(TextField), 'ما الأعمال الصالحة؟');
    await tester.pump();
    await tester.tap(find.byTooltip('إرسال الرسالة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(find.text('المصادر والمراجع'), findsOneWidget);
    expect(find.byTooltip('نسخ الإجابة'), findsOneWidget);
    expect(find.byTooltip('الإبلاغ عن الإجابة'), findsOneWidget);
    expect(find.byTooltip('إجابة مفيدة'), findsNothing);
    expect(find.byTooltip('إجابة غير مفيدة'), findsNothing);

    expect(tester.takeException(), isNull);
  });

  testWidgets('copy toast fades and slides in from the right', (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => null,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await pumpAssistant(tester, size: const Size(393, 852));
    await tester.enterText(find.byType(TextField).first, 'سؤال للنسخ');
    await tester.pump();
    await tester.tap(find.byTooltip('إرسال الرسالة'));
    await tester.pump();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('نسخ الإجابة'));
    await tester.pump();
    final toast = find.text('تم نسخ الإجابة');
    expect(toast, findsOneWidget);
    final enteringPosition = tester.getRect(toast).center.dx;
    await tester.pump(const Duration(milliseconds: 140));
    expect(tester.getRect(toast).center.dx, lessThan(enteringPosition));
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(toast, findsNothing);
  });

  testWidgets('mock reference details and answer reporting work', (
    tester,
  ) async {
    final source = MockAssistantDataSource(replyDelay: Duration.zero);
    await pumpAssistant(tester, size: const Size(393, 852), dataSource: source);
    await tester.enterText(find.byType(TextField).first, 'ما الأعمال الصالحة؟');
    await tester.pump();
    await tester.tap(find.byTooltip('إرسال الرسالة'));
    await tester.pumpAndSettle();
    expect(find.text('مصدر للعرض ١ — غير موثق'), findsOneWidget);
    expect(find.byIcon(Icons.thumb_up_outlined), findsNothing);
    await tester.ensureVisible(find.text('مصدر للعرض ١ — غير موثق'));
    await tester.tap(find.text('مصدر للعرض ١ — غير موثق'));
    await tester.pumpAndSettle();
    expect(
      find.text('بيانات واجهة توضيحية فقط، ولا تشير إلى مصدر حقيقي.'),
      findsOneWidget,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('الإبلاغ عن الإجابة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سبب آخر'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'سبب توضيحي');
    await tester.tap(find.text('إرسال البلاغ'));
    await tester.pumpAndSettle();
    expect(find.text('تم الإبلاغ عن الإجابة'), findsOneWidget);
    expect(source.reports.values.single, 'سبب توضيحي');
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'ما معنى آية؟');
    await tester.pump();
    await tester.tap(find.byTooltip('إرسال الرسالة'));
    await tester.pumpAndSettle();
    expect(find.text('لا تتوفر مصادر موثوقة لهذه الإجابة.'), findsOneWidget);
  });

  testWidgets('send errors can be simulated and retried without duplicates', (
    tester,
  ) async {
    final failures = MockAssistantFailureController()
      ..failNext(MockAssistantOperation.sendMessage);
    final source = MockAssistantDataSource(
      failureController: failures,
      replyDelay: Duration.zero,
    );
    await pumpAssistant(tester, size: const Size(393, 852), dataSource: source);
    await tester.enterText(find.byType(TextField).first, 'سؤال عن الصلاة');
    await tester.pump();
    await tester.tap(find.byTooltip('إرسال الرسالة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('تعذّر إرسال رسالتك'), findsOneWidget);

    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('سؤال عن الصلاة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('history load failures have a retry action', (tester) async {
    final failures = MockAssistantFailureController()
      ..failNext(MockAssistantOperation.loadHistory)
      ..failNext(MockAssistantOperation.loadHistory);
    final source = MockAssistantDataSource(failureController: failures);
    await pumpAssistant(tester, size: const Size(393, 852), dataSource: source);
    await tester.tap(find.byIcon(Icons.history_rounded));
    await tester.pumpAndSettle();
    expect(
      find.text('تعذّر تحميل سجل المحادثات. حاول مرة أخرى.'),
      findsOneWidget,
    );

    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();
    expect(find.text('ستظهر محادثاتك هنا أثناء هذه الجلسة.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long mock answers remain scrollable without overflow', (
    tester,
  ) async {
    final source = MockAssistantDataSource(replyDelay: Duration.zero);
    await pumpAssistant(tester, size: const Size(393, 852), dataSource: source);
    await tester.enterText(find.byType(TextField).first, 'أريد إجابة طويلة');
    await tester.pump();
    await tester.tap(find.byTooltip('إرسال الرسالة'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('نموذج إجابة طويلة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide screen keeps the composer and chat within the viewport', (
    tester,
  ) async {
    await pumpAssistant(tester, size: const Size(1024, 768));
    final fieldRect = tester.getRect(find.byType(TextField));
    expect(fieldRect.right, lessThanOrEqualTo(1024));
    expect(fieldRect.bottom, lessThanOrEqualTo(768));
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape and larger text stay scrollable and usable', (
    tester,
  ) async {
    await pumpAssistant(tester, size: const Size(852, 393), textScale: 1.35);
    final composer = tester.getRect(find.byType(TextField));
    expect(composer.bottom, lessThanOrEqualTo(393));
    expect(tester.takeException(), isNull);
  });

  testWidgets('composer remains visible above the software keyboard', (
    tester,
  ) async {
    await pumpAssistant(tester, size: const Size(393, 852));
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = const FakeViewPadding(bottom: 290);
    await tester.pumpAndSettle();

    final composer = tester.getRect(find.byType(TextField));
    expect(composer.bottom, lessThanOrEqualTo(562));
    expect(tester.takeException(), isNull);
  });

  testWidgets('history uses a scrollable list for many conversations', (
    tester,
  ) async {
    final source = MockAssistantDataSource(replyDelay: Duration.zero);
    for (var index = 0; index < 12; index++) {
      final conversation = await source.createConversation();
      await source.renameConversation(id: conversation.id, title: 'سجل $index');
    }
    await pumpAssistant(tester, size: const Size(393, 852), dataSource: source);
    await tester.tap(find.byIcon(Icons.history_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    final list = find.byType(ListView);
    expect(list, findsOneWidget);
    final scrollable = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    );
    expect(
      tester.state<ScrollableState>(scrollable).position.maxScrollExtent,
      greaterThan(0),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('formats headings, quotations, lists, and references', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: LightTheme.data,
        locale: const Locale('ar', 'EG'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: AssistantMessageBubble(
                message: AssistantMessage(
                  id: 'formatted-answer',
                  role: MessageRole.assistant,
                  createdAt: DateTime(2026, 11, 12, 10, 30),
                  text: 'شرح موجز للمعنى.',
                  answer: AssistantAnswer(
                    segments: [
                      AssistantAnswerSegment(
                        type: AssistantAnswerSegmentType.heading,
                        text: 'معنى الآية',
                      ),
                      AssistantAnswerSegment(
                        type: AssistantAnswerSegmentType.paragraph,
                        text: 'شرح موجز للمعنى.',
                      ),
                      AssistantAnswerSegment(
                        type: AssistantAnswerSegmentType.quotation,
                        text: '﴿نص الآية﴾',
                      ),
                      AssistantAnswerSegment(
                        type: AssistantAnswerSegmentType.bullet,
                        text: 'الفائدة الأولى',
                      ),
                      AssistantAnswerSegment(
                        type: AssistantAnswerSegmentType.bullet,
                        text: 'الفائدة الثانية',
                      ),
                    ],
                    references: [
                      AssistantAnswerReference(
                        title: 'القرآن الكريم',
                        details: 'موضع توضيحي',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('معنى الآية'), findsOneWidget);
    expect(find.text('شرح موجز للمعنى.'), findsOneWidget);
    expect(find.text('﴿نص الآية﴾'), findsOneWidget);
    expect(find.text('الفائدة الأولى'), findsOneWidget);
    expect(find.text('الفائدة الثانية'), findsOneWidget);
    expect(find.text('المصادر والمراجع'), findsOneWidget);
    expect(find.text('القرآن الكريم'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'user messages stay on the right and assistant replies on the left',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          theme: LightTheme.data,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Column(
                children: [
                  AssistantMessageBubble(
                    message: AssistantMessage(
                      id: 'user',
                      role: MessageRole.user,
                      createdAt: DateTime(2026),
                      text: 'سؤال المستخدم',
                    ),
                  ),
                  AssistantMessageBubble(
                    message: AssistantMessage(
                      id: 'assistant',
                      role: MessageRole.assistant,
                      createdAt: DateTime(2026),
                      text: 'رد المساعد',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final userBubble = tester.getRect(find.text('سؤال المستخدم'));
      final assistantBubble = tester.getRect(find.text('رد المساعد'));
      expect(userBubble.center.dx, greaterThan(assistantBubble.center.dx));
    },
  );
}

class _MockAssistantAnswerDataSource implements AssistantAnswerDataSource {
  const _MockAssistantAnswerDataSource(this.dataSource);

  final MockAssistantDataSource dataSource;

  @override
  Future<AssistantAnswer> answer(
    String question, {
    List<AssistantMessage> conversationHistory = const [],
  }) => dataSource.createMockAnswer(question);
}
