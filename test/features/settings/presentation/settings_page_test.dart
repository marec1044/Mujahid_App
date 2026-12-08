import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/auth/domain/entities/app_user.dart';
import 'package:mujahid/features/settings/presentation/pages/settings_page.dart';
import 'package:mujahid/features/settings/presentation/widgets/user_account_section.dart';

import '../../auth/test_support.dart';

const _user = AppUser(
  uid: 'user-1',
  email: 'maryam@example.com',
  displayName: 'مريم أحمد',
);

void main() {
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

  testWidgets('settings page shows the account and still offers no sign-out', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          authRepository: FakeAuthRepository(currentUser: _user),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('معلومات الحساب'), findsOneWidget);
    expect(find.text('مريم أحمد'), findsOneWidget);
    expect(find.text('maryam@example.com'), findsOneWidget);
    expect(find.text('تسجيل الخروج'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings page greets the account-loading state safely', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: SettingsPage(authRepository: FakeAuthRepository())),
    );
    await tester.pump();

    expect(find.text('جارٍ التحميل…'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
