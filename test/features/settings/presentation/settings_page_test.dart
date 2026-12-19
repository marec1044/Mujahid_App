import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_routes.dart';
import 'package:mujahid/app/theme/theme_controller.dart';
import 'package:mujahid/features/auth/domain/entities/app_user.dart';
import 'package:mujahid/features/prayer/data/prayer_reminder_settings.dart';
import 'package:mujahid/features/settings/presentation/pages/settings_page.dart';
import 'package:mujahid/features/settings/presentation/widgets/user_account_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/test_support.dart';

const _user = AppUser(
  uid: 'user-1',
  email: 'maryam@example.com',
  displayName: 'مريم أحمد',
);

class _TrackingAuthRepository extends FakeAuthRepository {
  _TrackingAuthRepository({super.currentUser, this.throwOnLogout = false});

  final bool throwOnLogout;
  int logoutCalls = 0;

  @override
  Future<void> logout() async {
    logoutCalls++;
    if (throwOnLogout) throw StateError('network down');
  }
}

Future<GoRouter> _pumpSettings(
  WidgetTester tester, {
  required FakeAuthRepository repository,
}) async {
  tester.view.physicalSize = const Size(430, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: AppRoutes.settings,
    routes: [
      GoRoute(
        path: AppRoutes.settings,
        builder: (_, _) => SettingsPage(authRepository: repository),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (_, _) => const Scaffold(body: Text('صفحة الدخول')),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (_, _) => const Scaffold(body: Text('صفحة الرئيسية')),
      ),
      GoRoute(
        path: AppRoutes.prayer,
        builder: (_, _) => const Scaffold(body: Text('صفحة الصلاة')),
      ),
      GoRoute(
        path: AppRoutes.quran,
        builder: (_, _) => const Scaffold(body: Text('صفحة القرآن')),
      ),
      GoRoute(
        path: AppRoutes.aiAssistant,
        builder: (_, _) => const Scaffold(body: Text('صفحة المساعد')),
      ),
      GoRoute(
        path: AppRoutes.fajrCompanions,
        builder: (_, _) => const Scaffold(body: Text('صفحة رفقاء الفجر')),
      ),
    ],
  );
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pump();
  await tester.pump();
  return router;
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
}

Future<void> _scrollToAdhanSettings(WidgetTester tester) async {
  await _scrollTo(tester, find.text('صوت الأذان'));
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find.byType(Slider).evaluate().isNotEmpty) return;
  }
  fail('Adhan settings did not finish loading.');
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppThemeController.mode.value = ThemeMode.light;
  });

  tearDown(() {
    AppThemeController.mode.value = ThemeMode.light;
  });

  group('UserAccountSection', () {
    testWidgets('shows the name and email read-only', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: UserAccountSection(user: _user)),
        ),
      );

      expect(find.text('معلومات الحساب'), findsOneWidget);
      expect(find.text('مريم أحمد'), findsOneWidget);
      expect(find.text('maryam@example.com'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('تسجيل الخروج'), findsNothing);
    });

    testWidgets('shows a loading placeholder until the account arrives', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: UserAccountSection(user: null))),
      );

      expect(find.text('جارٍ التحميل…'), findsNWidgets(2));
    });

    testWidgets('shows a neutral value for a missing email', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: UserAccountSection(
              user: AppUser(uid: 'user-2', displayName: 'خالد'),
            ),
          ),
        ),
      );

      expect(find.text('خالد'), findsOneWidget);
      expect(find.text('غير متاح'), findsOneWidget);
    });

    testWidgets('labels a Google-linked account', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: UserAccountSection(
              user: AppUser(uid: 'user-3', providerIds: ['google.com']),
            ),
          ),
        ),
      );

      expect(find.text('بيانات حسابك من Google'), findsOneWidget);
    });

    testWidgets('uses a generic subtitle for email/password accounts', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: UserAccountSection(
              user: AppUser(uid: 'user-4', providerIds: ['password']),
            ),
          ),
        ),
      );

      expect(find.text('بيانات حسابك من Google'), findsNothing);
      expect(find.text('بيانات حسابك'), findsOneWidget);
    });
  });

  testWidgets('settings page shows the account and the sign-out action', (
    tester,
  ) async {
    await _pumpSettings(
      tester,
      repository: _TrackingAuthRepository(currentUser: _user),
    );

    expect(find.text('معلومات الحساب'), findsOneWidget);
    expect(find.text('مريم أحمد'), findsOneWidget);
    expect(find.text('maryam@example.com'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    await _scrollTo(tester, find.text('تسجيل الخروج'));
    expect(find.widgetWithText(OutlinedButton, 'تسجيل الخروج'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings page greets the account-loading state safely', (
    tester,
  ) async {
    await _pumpSettings(tester, repository: FakeAuthRepository());

    expect(find.text('جارٍ التحميل…'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('theme switch toggles between light and dark modes', (
    tester,
  ) async {
    await _pumpSettings(tester, repository: FakeAuthRepository());

    expect(find.text('الوضع الفاتح'), findsOneWidget);
    await _scrollTo(tester, find.text('الوضع الفاتح'));
    await tester.tap(find.text('الوضع الفاتح'));
    await tester.pump();

    expect(AppThemeController.mode.value, ThemeMode.dark);
    expect(find.text('الوضع الداكن'), findsOneWidget);
    expect(find.text('الوضع الفاتح'), findsNothing);

    await tester.tap(find.text('الوضع الداكن'));
    await tester.pump();

    expect(AppThemeController.mode.value, ThemeMode.light);
    expect(find.text('الوضع الفاتح'), findsOneWidget);
  });

  testWidgets('selecting Abdulbasit persists even after reloading settings', (
    tester,
  ) async {
    await _pumpSettings(tester, repository: FakeAuthRepository());
    await _scrollToAdhanSettings(tester);

    expect(find.byKey(const ValueKey('naqshabandi')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('naqshabandi')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عبدالباسط عبدالصمد').last);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('abdulbasit')), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('prayer_adhan_voice'), 'abdulbasit');
    for (var i = 0; i < 5; i++) {
      expect(prefs.getString('prayer_adhan_voice_for_$i'), 'abdulbasit');
    }
    final reloaded = await PrayerReminderSettings.load();
    expect(reloaded.defaultMuadhdhinId, 'abdulbasit');
    expect(reloaded.muadhdhinIdsByPrayer, List<String>.filled(5, 'abdulbasit'));
  });

  testWidgets('changing the default voice keeps explicit per-prayer voices', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'prayer_adhan_voice_migrated_v1': true,
      'prayer_adhan_voice': 'naqshabandi',
      'prayer_adhan_voice_for_0': 'nasser',
      'prayer_adhan_voice_for_1': 'naqshabandi',
      'prayer_adhan_voice_for_2': 'naqshabandi',
      'prayer_adhan_voice_for_3': 'naqshabandi',
      'prayer_adhan_voice_for_4': 'naqshabandi',
    });
    await _pumpSettings(tester, repository: FakeAuthRepository());
    await _scrollToAdhanSettings(tester);

    await tester.tap(find.byKey(const ValueKey('naqshabandi')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مشاري العفاسي').last);
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('prayer_adhan_voice'), 'mishary');
    expect(prefs.getString('prayer_adhan_voice_for_0'), 'nasser');
    for (var i = 1; i < 5; i++) {
      expect(prefs.getString('prayer_adhan_voice_for_$i'), 'mishary');
    }
  });

  testWidgets('volume slider saves on release and restores on remount', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'prayer_adhan_voice_migrated_v1': true,
      'prayer_adhan_volume_percent': 80,
    });
    await _pumpSettings(tester, repository: FakeAuthRepository());
    await _scrollToAdhanSettings(tester);

    expect(tester.widget<Slider>(find.byType(Slider)).value, 80);
    await tester.drag(find.byType(Slider), const Offset(-120, 0));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getInt('prayer_adhan_volume_percent');
    expect(stored, isNotNull);
    expect(stored, lessThan(80));
    expect(stored, greaterThanOrEqualTo(0));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await _pumpSettings(tester, repository: FakeAuthRepository());
    await _scrollToAdhanSettings(tester);

    expect(tester.widget<Slider>(find.byType(Slider)).value, stored);
    expect(find.text('$stored%'), findsWidgets);
  });

  testWidgets('sign-out cancel keeps the user on settings', (tester) async {
    final repository = _TrackingAuthRepository(currentUser: _user);
    final router = await _pumpSettings(tester, repository: repository);

    await _scrollTo(tester, find.text('تسجيل الخروج'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'تسجيل الخروج'));
    await tester.pumpAndSettle();

    expect(find.text('تسجيل الخروج؟'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'إلغاء'));
    await tester.pumpAndSettle();

    expect(repository.logoutCalls, 0);
    expect(find.text('تسجيل الخروج؟'), findsNothing);
    expect(router.state.uri.path, AppRoutes.settings);
  });

  testWidgets('sign-out confirm logs out and opens the login route', (
    tester,
  ) async {
    final repository = _TrackingAuthRepository(currentUser: _user);
    final router = await _pumpSettings(tester, repository: repository);

    await _scrollTo(tester, find.text('تسجيل الخروج'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'تسجيل الخروج'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'تسجيل الخروج'));
    await tester.pumpAndSettle();

    expect(repository.logoutCalls, 1);
    expect(router.state.uri.path, AppRoutes.login);
    expect(find.text('صفحة الدخول'), findsOneWidget);
  });

  testWidgets('sign-out failure shows an error and re-enables the button', (
    tester,
  ) async {
    final repository = _TrackingAuthRepository(
      currentUser: _user,
      throwOnLogout: true,
    );
    final router = await _pumpSettings(tester, repository: repository);

    await _scrollTo(tester, find.text('تسجيل الخروج'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'تسجيل الخروج'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'تسجيل الخروج'));
    await tester.pumpAndSettle();

    expect(repository.logoutCalls, 1);
    expect(router.state.uri.path, AppRoutes.settings);
    expect(find.textContaining('تعذّر تسجيل الخروج'), findsOneWidget);
    final button = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'تسجيل الخروج'),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets(
    'settings page shows the notifications center and share app section',
    (tester) async {
      await _pumpSettings(tester, repository: FakeAuthRepository());

      await _scrollTo(tester, find.text('مركز الإشعارات'));
      expect(find.text('مركز الإشعارات'), findsOneWidget);
      expect(find.text('كل الإشعارات في مكان واحد'), findsOneWidget);

      await _scrollTo(tester, find.text('أذكار الصباح والمساء'));
      expect(find.text('أذكار الصباح والمساء'), findsOneWidget);
      expect(find.text('وقت أذكار الصباح'), findsOneWidget);
      expect(find.text('٦:٣٠ صباحًا'), findsOneWidget);

      await _scrollTo(tester, find.text('شارك التطبيق مع أصدقائك'));
      expect(find.text('شارك التطبيق مع أصدقائك'), findsOneWidget);
      expect(
        find.widgetWithText(OutlinedButton, 'مشاركة التطبيق'),
        findsOneWidget,
      );
    },
  );

  testWidgets('bottom navigation leaves settings for home and prayer', (
    tester,
  ) async {
    final homeRouter = await _pumpSettings(
      tester,
      repository: FakeAuthRepository(),
    );
    await tester.tap(find.text('الرئيسية'));
    await tester.pumpAndSettle();
    expect(homeRouter.state.uri.path, AppRoutes.home);
    expect(find.text('صفحة الرئيسية'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final prayerRouter = await _pumpSettings(
      tester,
      repository: FakeAuthRepository(),
    );
    await tester.tap(find.text('الصلاة'));
    await tester.pumpAndSettle();
    expect(prayerRouter.state.uri.path, AppRoutes.prayer);
    expect(find.text('صفحة الصلاة'), findsOneWidget);
  });
}
