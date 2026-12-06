import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mujahid/features/auth/domain/entities/app_user.dart';
import 'package:mujahid/features/auth/presentation/widgets/auth_user_builder.dart';
import 'package:mujahid/features/auth/presentation/widgets/user_greeting.dart';

import '../test_support.dart';

const _user = AppUser(
  uid: 'user-1',
  email: 'sara@example.com',
  displayName: 'سارة أحمد',
);

void main() {
  group('UserGreeting', () {
    test('falls back to the plain greeting without a usable name', () {
      expect(UserGreeting.textFor(null), 'أهلاً');
      expect(UserGreeting.textFor(''), 'أهلاً');
      expect(UserGreeting.textFor('   '), 'أهلاً');
    });

    test('uses only the first name, including mixed scripts', () {
      expect(UserGreeting.textFor('سارة أحمد'), 'أهلاً، سارة');
      expect(UserGreeting.textFor('Sara Ahmed'), 'أهلاً، Sara');
      expect(UserGreeting.textFor('  Sara   سارة  '), 'أهلاً، Sara');
    });

    testWidgets('renders the greeting right-to-left on one line', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: UserGreeting(user: _user)),
        ),
      );

      final text = tester.widget<Text>(find.text('أهلاً، سارة'));
      expect(text.textDirection, TextDirection.rtl);
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    });

    testWidgets('long first names stay on one ellipsized line', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 120,
              child: UserGreeting(
                user: AppUser(
                  uid: 'user-2',
                  displayName: 'عبدالرحمنالطويلجدامنغيرمسافات في بقية الاسم',
                ),
              ),
            ),
          ),
        ),
      );

      final text = tester.widget<Text>(find.textContaining('أهلاً، عبدالرحمن'));
      expect(text.maxLines, 1);
      expect(text.softWrap, isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('AuthUserBuilder', () {
    testWidgets('starts at the plain greeting and updates from the stream', (
      tester,
    ) async {
      final changes = StreamController<AppUser?>();
      addTearDown(changes.close);
      final repository = FakeAuthRepository(changes: changes.stream);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AuthUserBuilder(
              repository: repository,
              builder: (context, user) => UserGreeting(user: user),
            ),
          ),
        ),
      );

      expect(find.text('أهلاً'), findsOneWidget);

      changes.add(_user);
      await tester.pump();

      expect(find.text('أهلاً، سارة'), findsOneWidget);
      expect(find.text('أهلاً'), findsNothing);
    });

    testWidgets('uses the already signed-in user on the first frame', (
      tester,
    ) async {
      final repository = FakeAuthRepository(currentUser: _user);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AuthUserBuilder(
              repository: repository,
              builder: (context, user) => UserGreeting(user: user),
            ),
          ),
        ),
      );

      expect(find.text('أهلاً، سارة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
