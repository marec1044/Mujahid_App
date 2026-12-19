import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/app/theme/light_theme.dart';
import 'package:mujahid/features/hadith/data/repositories/hadith_repository_provider.dart';
import 'package:mujahid/features/hadith/domain/entities/hadith.dart';
import 'package:mujahid/features/hadith/domain/repositories/hadith_repository.dart';
import 'package:mujahid/features/home/presentation/pages/home_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeHadithRepository implements HadithRepository {
  _FakeHadithRepository({required this.daily});

  final Future<Hadith> Function(DateTime date) daily;

  @override
  Future<Hadith> getDailyHadith(DateTime date) => daily(date);

  @override
  Future<List<Hadith>> getHadiths({int limit = 20, int offset = 0}) =>
      throw UnimplementedError();

  @override
  Future<Hadith?> getHadith(String id) => throw UnimplementedError();

  @override
  Future<List<HadithBook>> getBooks() => throw UnimplementedError();

  @override
  Future<int> getCount() => throw UnimplementedError();

  @override
  Future<List<Hadith>> search(String query, {int limit = 20, int offset = 0}) =>
      throw UnimplementedError();
}

const _sampleHadith = Hadith(
  id: 'bukhari:64',
  book: HadithBook(id: 'bukhari', name: 'صحيح البخاري'),
  number: 64,
  text: 'نعم الحديث التجريبي لاختبار بطاقة حديث اليوم',
);

Future<GoRouter> _pumpHome(
  WidgetTester tester,
  HadithRepository repository,
) async {
  SharedPreferences.setMockInitialValues({});
  HadithRepositoryProvider.override = repository;
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    HadithRepositoryProvider.override = null;
  });

  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      GoRoute(path: AppRoutes.home, builder: (_, _) => const HomePage()),
      GoRoute(
        path: AppRoutes.hadith,
        builder: (_, _) => const Scaffold(body: Text('صفحة الأحاديث')),
      ),
      GoRoute(
        path: AppRoutes.hadithDetail,
        name: 'hadith-detail',
        builder: (_, state) => Scaffold(
          body: Text('تفاصيل الحديث ${state.pathParameters['hadithId']}'),
        ),
      ),
    ],
  );
  await tester.pumpWidget(
    MaterialApp.router(theme: LightTheme.data, routerConfig: router),
  );
  await tester.pump();
  return router;
}

Future<void> _scrollToDailyHadith(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('حديث اليوم'),
    350,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
}

void main() {
  testWidgets('daily hadith shows loading then the Arabic source and text', (
    tester,
  ) async {
    final completer = Completer<Hadith>();
    await _pumpHome(
      tester,
      _FakeHadithRepository(daily: (_) => completer.future),
    );

    await _scrollToDailyHadith(tester);
    expect(find.text('حديث اليوم'), findsOneWidget);
    expect(find.text('جديد كل يوم'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNWidgets(2));
    expect(find.text(_sampleHadith.text), findsNothing);

    completer.complete(_sampleHadith);
    await tester.pump();
    await tester.pump();

    expect(find.text(_sampleHadith.text), findsOneWidget);
    expect(find.text('صحيح البخاري ٦٤'), findsOneWidget);
    expect(find.text('صحيح البخاري'), findsOneWidget);
    expect(find.text('جديد كل يوم'), findsNothing);
    expect(find.textContaining('bukhari 64'), findsNothing);
  });

  testWidgets('daily hadith shows an error state when loading fails', (
    tester,
  ) async {
    final router = await _pumpHome(
      tester,
      _FakeHadithRepository(daily: (_) async => throw StateError('offline')),
    );
    await tester.pump();
    await tester.pump();

    await _scrollToDailyHadith(tester);
    expect(find.text('تعذّر تحميل الحديث'), findsOneWidget);
    expect(find.text('جديد كل يوم'), findsOneWidget);
    // Only the prayer countdown ring remains; the hadith spinner is gone.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.tap(find.text('تعذّر تحميل الحديث'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(router.state.uri.path, AppRoutes.hadith);
    expect(find.text('صفحة الأحاديث'), findsOneWidget);
  });

  testWidgets('tapping the daily hadith opens its detail page', (tester) async {
    final router = await _pumpHome(
      tester,
      _FakeHadithRepository(daily: (_) async => _sampleHadith),
    );
    await tester.pump();
    await tester.pump();

    await _scrollToDailyHadith(tester);
    await tester.tap(find.text(_sampleHadith.text));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('تفاصيل الحديث bukhari:64'), findsOneWidget);
    expect(router.state.pathParameters['hadithId'], 'bukhari:64');
  });
}
