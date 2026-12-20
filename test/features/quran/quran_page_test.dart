import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mujahid/features/quran/data/repositories/quranenc_content_repository.dart';
import 'package:mujahid/features/quran/presentation/pages/quran_page.dart';
import 'package:mujahid/features/quran/data/repositories/tanzil_quran_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, null)
      ..setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/share'),
        null,
      );
  });

  Future<void> pumpReader(WidgetTester tester) async {
    // Parse the bundled source before mounting the page. Widget tests run asset
    // bundle loads on a separate async path; priming it avoids racing the
    // reader's own asynchronous load with the test pumps below.
    await tester.runAsync(() => QuranCatalog.load());
    await tester.pumpWidget(const MaterialApp(home: QuranPage()));
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      if (find.textContaining('صفحة ١ من ٦٠٤').evaluate().isNotEmpty) {
        return;
      }
    }
    fail('The official Quran reader did not finish loading.');
  }

  Future<void> tapSection(WidgetTester tester, String label) async {
    final target = find.widgetWithText(ChoiceChip, label);
    if (target.evaluate().isNotEmpty) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
    } else {
      await tester.tap(find.byTooltip('قائمة أقسام القرآن').first);
      await tester.pumpAndSettle();
      final menuItem = find.text(label).last;
      await tester.ensureVisible(menuItem);
      await tester.pumpAndSettle();
      await tester.tap(menuItem);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('Quran dashboard exposes dedicated feature pages', (
    tester,
  ) async {
    await pumpReader(tester);
    await tapSection(tester, 'الرئيسية');
    expect(find.text('القرآن الكريم'), findsWidgets);
    expect(find.textContaining('متابعة القراءة'), findsOneWidget);

    await tester.tap(find.text('التلاوة'));
    await tester.pumpAndSettle();
    expect(find.text('التلاوة والاستماع'), findsOneWidget);
    expect(find.text('تشغيل'), findsOneWidget);

    await tapSection(tester, 'القراء');
    expect(find.text('القراء'), findsWidgets);

    await tapSection(tester, 'التفسير');
    expect(find.text('التفسير والتدبر'), findsOneWidget);

    await tapSection(tester, 'الترجمة');
    expect(find.text('ترجمة المعاني'), findsOneWidget);
  });

  testWidgets('shows official text and Tanzil page metadata', (tester) async {
    await pumpReader(tester);

    expect(find.text('سُورَةُ الفاتحة'), findsWidgets);
    expect(find.text('صفحة ١ من ٦٠٤'), findsOneWidget);
    expect(find.text('جزء ١'), findsOneWidget);
    expect(find.textContaining('حزب ١'), findsOneWidget);
    expect(
      find.textContaining('بِسْمِ', findRichText: true, skipOffstage: false),
      findsWidgets,
    );

    await tester.tap(find.byIcon(Icons.bookmark_add_outlined).first);
    await tester.pumpAndSettle();
    await tapSection(tester, 'علاماتي');
    await tester.pumpAndSettle();

    expect(find.textContaining('صفحة ١'), findsOneWidget);
    await tester.tap(find.byTooltip('تسمية العلامة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ورد الصباح');
    await tester.tap(find.text('حفظ الاسم'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ورد الصباح'), findsOneWidget);
  });

  testWidgets('hide mode preserves verse markers and restores exact text', (
    tester,
  ) async {
    await pumpReader(tester);
    final firstVerse = (await tester.runAsync(
      () => QuranCatalog.load(),
    ))!.surah(1)!.verses.first.text;
    expect(find.textContaining(firstVerse, findRichText: true), findsOneWidget);

    await tester.tap(find.byTooltip('المزيد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إخفاء الآيات'));
    await tester.pumpAndSettle();
    expect(find.textContaining(firstVerse, findRichText: true), findsNothing);
    expect(find.textContaining('ـ', findRichText: true), findsWidgets);
    expect(
      find.byKey(const ValueKey('quran.verse.marker.1:1')),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('المزيد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إظهار الآيات'));
    await tester.pumpAndSettle();
    expect(find.textContaining(firstVerse, findRichText: true), findsOneWidget);
  });

  testWidgets('verse action sheet matches requested order and verse header', (
    tester,
  ) async {
    await pumpReader(tester);
    await tester.tap(find.byKey(const ValueKey('quran.verse.marker.1:1')));
    await tester.pumpAndSettle();

    expect(find.text('الفاتحة - الآية ١'), findsOneWidget);
    expect(find.text('استمع'), findsOneWidget);
    expect(find.text('ترجمة'), findsOneWidget);
    expect(find.text('تفسير'), findsOneWidget);
    expect(find.text('أضف إشارة مرجعية'), findsOneWidget);
    expect(find.text('المتشابهات'), findsOneWidget);
    expect(find.text('راجع 4 آيات متشابهة'), findsOneWidget);
    for (final label in ['نسخ', 'شارك']) {
      final row = find.text(label);
      await tester.scrollUntilVisible(
        row,
        90,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      expect(row, findsOneWidget);
    }

    await tester.tap(find.byKey(const ValueKey('quran.verseActions.close')));
    await tester.pumpAndSettle();
    expect(find.text('الفاتحة - الآية ١'), findsNothing);
  });

  testWidgets('opening another ayah refreshes the action sheet reference', (
    tester,
  ) async {
    await pumpReader(tester);
    await tester.tap(find.byKey(const ValueKey('quran.verse.marker.1:1')));
    await tester.pumpAndSettle();
    expect(find.text('الفاتحة - الآية ١'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('quran.verseActions.close')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('quran.verse.marker.1:2')));
    await tester.pumpAndSettle();
    expect(find.text('الفاتحة - الآية ٢'), findsOneWidget);
  });

  testWidgets('reader settings expose working reader and audio controls', (
    tester,
  ) async {
    await pumpReader(tester);
    await tester.tap(find.byTooltip('إعدادات المصحف والتلاوة'));
    await tester.pumpAndSettle();

    expect(find.text('إعدادات القراءة'), findsOneWidget);
    expect(find.text('القارئ'), findsOneWidget);
    expect(find.text('سرعة التلاوة'), findsOneWidget);
    expect(find.text('تكرار السورة الحالية'), findsOneWidget);
    expect(find.text('لون قراءة هادئ'), findsOneWidget);
    expect(find.text('صفحات'), findsOneWidget);
    expect(find.text('سورة كاملة'), findsOneWidget);

    final audioRate = find.byType(DropdownButton<double>);
    await tester.ensureVisible(audioRate);
    await tester.pumpAndSettle();
    await tester.tap(audioRate);
    await tester.pumpAndSettle();
    expect(find.text('0.5x'), findsOneWidget);
    expect(find.text('1.75x'), findsOneWidget);
    await tester.tap(find.text('1.75x').last);
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getDouble(
        'quran.reader.audioRate',
      ),
      1.75,
    );

    await tester.ensureVisible(audioRate);
    await tester.pumpAndSettle();
    await tester.tap(audioRate);
    await tester.pumpAndSettle();
    await tester.tap(find.text('0.5x').last);
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getDouble(
        'quran.reader.audioRate',
      ),
      0.5,
    );
  });

  testWidgets('expanded audio player keeps page controls and stays in bounds', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await pumpReader(tester);

    await tester.tap(find.byTooltip('المزيد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إظهار مشغل التلاوة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('تسجيل كامل'), findsOneWidget);
    expect(find.byTooltip('إيقاف التلاوة'), findsOneWidget);
    expect(find.byTooltip('السورة التالية'), findsOneWidget);
    expect(find.byTooltip('الصفحة التالية'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('المزيد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('طي مشغل التلاوة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('تسجيل كامل'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('verse actions bookmark, copy, and share real verse reference', (
    tester,
  ) async {
    await pumpReader(tester);
    String? copiedText;
    String? sharedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      })
      ..setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/share'),
        (call) async {
          if (call.method == 'share') {
            sharedText = (call.arguments as Map)['text'] as String?;
          }
          return 'dev.fluttercommunity.plus/share/unavailable';
        },
      );

    Future<void> openFirstVerse() async {
      await tester.tap(find.byKey(const ValueKey('quran.verse.marker.1:1')));
      await tester.pumpAndSettle();
    }

    Future<void> tapAction(String label) async {
      final row = find.text(label);
      await tester.scrollUntilVisible(
        row,
        90,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    await openFirstVerse();
    await tapAction('أضف إشارة مرجعية');
    expect(
      (await SharedPreferences.getInstance()).getStringList(
        'quran.reader.bookmarks',
      ),
      contains('verse:1:1'),
    );

    await openFirstVerse();
    await tapAction('نسخ');
    expect(copiedText, contains('بِسْمِ'));
    expect(copiedText, contains('الفاتحة'));
    expect(copiedText, contains('١'));

    await openFirstVerse();
    await tapAction('شارك');
    expect(sharedText, contains('بِسْمِ'));
    expect(sharedText, contains('الفاتحة'));
    expect(sharedText, contains('١'));
  });

  testWidgets('translation and tafsir options request the selected verse', (
    tester,
  ) async {
    final content = _FakeQuranEncContentRepository();
    await tester.pumpWidget(
      MaterialApp(home: QuranPage(contentRepository: content)),
    );
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      if (find.textContaining('صفحة ١ من ٦٠٤').evaluate().isNotEmpty) {
        break;
      }
    }

    await tester.tap(find.byKey(const ValueKey('quran.verse.marker.1:1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ترجمة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English — الإنجليزية'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ترجمة اختبارية'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ترجمة موثوقة تجريبية'), findsOneWidget);
    expect(content.translationReference, '1:1');
    await tester.tap(find.text('إغلاق'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('quran.verse.marker.1:1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تفسير'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تفسير السعدي — اختبار'));
    await tester.pumpAndSettle();
    expect(find.textContaining('تفسير موثوق تجريبي'), findsOneWidget);
    expect(content.tafsirReference, '1:1');
  });

  testWidgets('similarity actions report missing verified source data', (
    tester,
  ) async {
    await pumpReader(tester);
    await tester.tap(find.byKey(const ValueKey('quran.verse.marker.1:1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المتشابهات'));
    await tester.pumpAndSettle();
    expect(find.text('المتشابهات'), findsOneWidget);
    expect(
      find.textContaining('لا توجد آيات متشابهة موثقة معروضة'),
      findsOneWidget,
    );
    await tester.tap(find.text('إغلاق'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('quran.verse.marker.1:1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('راجع 4 آيات متشابهة'));
    await tester.pumpAndSettle();
    expect(find.text('مراجعة المتشابهات'), findsOneWidget);
    expect(
      find.textContaining('لا توجد آيات متشابهة موثقة معروضة'),
      findsOneWidget,
    );
  });

  testWidgets('navigates through the surah index and page controls', (
    tester,
  ) async {
    await pumpReader(tester);

    await tapSection(tester, 'السور');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'البقرة');
    await tester.pumpAndSettle();
    await tester.tap(find.text('البقرة').last);
    await tester.pumpAndSettle();
    expect(find.text('سُورَةُ البقرة'), findsWidgets);

    await tester.tap(find.byTooltip('الصفحة التالية'));
    await tester.pumpAndSettle();
    final catalog = await QuranCatalog.load();
    final pageThreeFirstVerse = catalog.surah(2)!.verses[5].text;
    expect(
      find.textContaining(pageThreeFirstVerse, findRichText: true),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('الصفحة السابقة'));
    await tester.pumpAndSettle();
    final pageTwoFirstVerse = catalog.surah(2)!.verses.first.text;
    expect(
      find.textContaining(pageTwoFirstVerse, findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('switches between page and surah verse reading modes', (
    tester,
  ) async {
    await pumpReader(tester);
    final verse = (await QuranCatalog.load()).surah(1)!.verses[1].text;

    await tester.tap(find.byTooltip('إعدادات المصحف والتلاوة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('سورة كاملة'));
    await tester.pumpAndSettle();
    expect(find.byType(PageView), findsNothing);
    expect(find.text(verse, skipOffstage: false), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'quran.reader.displayPages',
      ),
      isFalse,
    );

    await tester.tap(find.text('صفحات'));
    await tester.pumpAndSettle();
    expect(find.byType(PageView), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(PageView))),
      TextDirection.rtl,
    );
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'quran.reader.displayPages',
      ),
      isTrue,
    );
  });

  testWidgets('reader pages swipe in RTL and show Uthmani type', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await pumpReader(tester);
    expect(find.byType(PageView), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text && widget.style?.fontFamily == 'QuranUthmani',
      ),
      findsWidgets,
    );

    await tester.fling(find.byType(PageView), const Offset(320, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.textContaining('صفحة ٢ من ٦٠٤'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('searches the surah index by English name and opens it', (
    tester,
  ) async {
    await pumpReader(tester);
    await tapSection(tester, 'السور');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'the opening');
    await tester.pumpAndSettle();

    expect(find.textContaining('The Opening'), findsOneWidget);
    expect(find.textContaining('Al-Faatiha'), findsOneWidget);
    expect(find.textContaining('٧ آية • مكية'), findsOneWidget);
    await tester.tap(find.text('الفاتحة').last);
    await tester.pumpAndSettle();
    expect(find.text('سُورَةُ الفاتحة'), findsWidgets);
  });

  testWidgets('searches by verse reference and restores the last location', (
    tester,
  ) async {
    await pumpReader(tester);
    await tapSection(tester, 'البحث');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField), '2:6');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.text('البقرة • الآية ٦'), findsOneWidget);
    await tester.tap(find.text('البقرة • الآية ٦'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('سُورَةُ البقرة'), findsWidgets);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('quran.reader.page'), 3);
    expect(prefs.getInt('quran.reader.surah'), 2);

    await tester.pumpWidget(const MaterialApp(home: QuranPage()));
    await tester.pumpAndSettle();
    await tapSection(tester, 'المصحف');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      if (find.text('سُورَةُ البقرة').evaluate().isNotEmpty) break;
    }
    expect(find.text('سُورَةُ البقرة'), findsWidgets);
  });

  testWidgets('restores local memorization and review state', (tester) async {
    SharedPreferences.setMockInitialValues({
      'quran.reader.memorizedVerses': ['1:1'],
      'quran.reader.reviewVerses': ['1:1'],
      'quran.reader.hideMemorized': true,
    });
    await pumpReader(tester);

    expect(find.textContaining('ـ', findRichText: true), findsOneWidget);
    await tapSection(tester, 'علاماتي');
    await tester.pumpAndSettle();
    expect(find.text('آيات للمراجعة'), findsOneWidget);
    expect(find.textContaining('الفاتحة • الآية ١'), findsOneWidget);
    await tester.tap(find.textContaining('الفاتحة • الآية ١'));
    await tester.pumpAndSettle();
    expect(find.text('سُورَةُ الفاتحة'), findsWidgets);

    await tapSection(tester, 'الختمة والورد');
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('إظهار آيات الحفظ'));
    await tester.tap(find.text('إظهار آيات الحفظ'));
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'quran.reader.hideMemorized',
      ),
      isFalse,
    );
  });

  testWidgets('navigates to selected juz and hizb using official anchors', (
    tester,
  ) async {
    await pumpReader(tester);
    final catalog = await QuranCatalog.load();

    await tester.tap(find.textContaining('جزء').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '2');
    await tester.tap(find.text('انتقال'));
    await tester.pumpAndSettle();

    final juzStart = catalog.locationForJuz(2)!;
    final juzVerse = catalog
        .surah(juzStart.surah)!
        .verses[juzStart.verse - 1]
        .text;
    expect(find.textContaining(juzVerse, findRichText: true), findsOneWidget);

    await tester.tap(find.textContaining('حزب').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '2');
    await tester.tap(find.text('انتقال'));
    await tester.pumpAndSettle();

    final hizbStart = catalog.locationForHizb(2)!;
    final hizbVerse = catalog
        .surah(hizbStart.surah)!
        .verses[hizbStart.verse - 1]
        .text;
    expect(find.textContaining(hizbVerse, findRichText: true), findsOneWidget);
  });

  test(
    'reads and validates official text and all Tanzil structure anchors',
    () async {
      final catalog = await QuranCatalog.load();

      expect(catalog.surahs, hasLength(114));
      expect(catalog.verses, hasLength(6236));
      expect(
        catalog.surahs.map((surah) => surah.number).toList(),
        List<int>.generate(114, (index) => index + 1),
      );
      var expectedGlobalVerse = 0;
      for (final surah in catalog.surahs) {
        expect(surah.verses, hasLength(surah.verseCount));
        for (var index = 0; index < surah.verses.length; index++) {
          final verse = surah.verses[index];
          expect(verse.surah, surah.number);
          expect(verse.number, index + 1);
          expect(verse.text.trim(), isNotEmpty);
          expectedGlobalVerse++;
        }
      }
      expect(expectedGlobalVerse, 6236);
      expect(catalog.surah(1)?.name, 'الفاتحة');
      expect(catalog.surah(1)?.englishName, 'The Opening');
      expect(catalog.surah(1)?.transliteratedName, 'Al-Faatiha');
      expect(catalog.surah(114)?.name, 'الناس');
      expect(catalog.surah(114)?.verses.last.number, 6);
      expect(catalog.hasStructuredMetadata, isTrue);
      expect(catalog.pages, hasLength(604));
      expect(catalog.juzs, hasLength(30));
      expect(catalog.hizbs, hasLength(60));
      expect(catalog.quarters, hasLength(240));
      expect(catalog.locationForSurah(114)?.page, 604);
      expect(catalog.locationForVerse(2, 6)?.page, 3);
      expect(catalog.versesForPage(3).first.surah, 2);
      expect(catalog.versesForPage(3).first.number, 6);
      final pagePartition = <String>{};
      for (var page = 1; page <= 604; page++) {
        final pageVerses = catalog.versesForPage(page);
        expect(pageVerses, isNotEmpty, reason: 'Page $page has no verses.');
        for (final verse in pageVerses) {
          expect(
            pagePartition.add('${verse.surah}:${verse.number}'),
            isTrue,
            reason:
                'Verse ${verse.surah}:${verse.number} appears on two pages.',
          );
        }
      }
      expect(pagePartition, hasLength(6236));
      final finalPage = catalog.versesForPage(604);
      expect(finalPage.first.surah, 112);
      expect(finalPage.last.surah, 114);
      expect(finalPage.last.number, 6);
      expect(catalog.search('ٱلحمد لله'), isNotEmpty);
    },
  );

  testWidgets('opens the final surah from the full official surah index', (
    tester,
  ) async {
    await pumpReader(tester);

    await tapSection(tester, 'السور');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'الناس');
    await tester.pumpAndSettle();
    await tester.tap(find.text('الناس').last);
    await tester.pumpAndSettle();

    expect(find.text('سُورَةُ الناس'), findsOneWidget);
    final finalVerse = (await QuranCatalog.load())
        .surah(114)!
        .verses
        .first
        .text;
    expect(
      find.textContaining(finalVerse, findRichText: true, skipOffstage: false),
      findsOneWidget,
    );
  });

  test('rejects incomplete Quran data instead of displaying it', () {
    expect(
      () => QuranCatalog.parse('<quran/>', '<quran/>'),
      throwsA(isA<FormatException>()),
    );
  });

  testWidgets('creates a local seven-day khatma plan', (tester) async {
    await pumpReader(tester);
    await tapSection(tester, 'الختمة والورد');
    await tester.pumpAndSettle();
    expect(find.text('ختمة وورد يومي'), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('7 يومًا').last);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('الورد التقريبي: ٨٧ صفحة يوميًا من أصل ٦٠٤ صفحات.'),
      findsOneWidget,
    );
    expect(
      (await SharedPreferences.getInstance()).getInt('quran.reader.khatmaDays'),
      7,
    );
  });

  testWidgets('renders the reader at a narrow mobile viewport', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpReader(tester);
    expect(find.text('سُورَةُ الفاتحة'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

class _FakeQuranEncContentRepository extends QuranEncContentRepository {
  String? translationReference;
  String? tafsirReference;

  final _translationEdition = const QuranEncEdition(
    key: 'test_translation',
    title: 'ترجمة اختبارية',
    version: '1',
    language: 'en',
  );
  final _tafsirEdition = const QuranEncEdition(
    key: 'test_tafsir',
    title: 'تفسير السعدي — اختبار',
    version: '1',
    language: 'ar',
  );

  @override
  Future<List<QuranEncEdition>> translations(String language) async => [
    _translationEdition,
  ];

  @override
  Future<List<QuranEncEdition>> tafsirs(String language) async => [
    _tafsirEdition,
  ];

  @override
  Future<QuranEncPassage> translation({
    required QuranEncEdition edition,
    required int surah,
    required int verse,
  }) async {
    translationReference = '$surah:$verse';
    return QuranEncPassage(
      text: 'ترجمة موثوقة تجريبية للاختبار',
      surah: surah,
      fromVerse: verse,
      toVerse: verse,
      edition: edition,
    );
  }

  @override
  Future<List<QuranEncPassage>> tafsir({
    required QuranEncEdition edition,
    required int surah,
    required int verse,
  }) async {
    tafsirReference = '$surah:$verse';
    return [
      QuranEncPassage(
        text: 'تفسير موثوق تجريبي للاختبار',
        surah: surah,
        fromVerse: verse,
        toVerse: verse,
        edition: edition,
      ),
    ];
  }

  @override
  void close() {}
}
