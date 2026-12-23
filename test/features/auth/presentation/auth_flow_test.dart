import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/features/auth/domain/entities/app_user.dart';
import 'package:mujahid/features/auth/domain/exceptions/auth_exception.dart';
import 'package:mujahid/features/auth/presentation/pages/login_page.dart';
import 'package:mujahid/features/auth/presentation/pages/reset_password_page.dart';
import 'package:mujahid/features/auth/presentation/pages/register_page.dart';
import '../test_support.dart';

class _Auth extends FakeAuthRepository {
  String? email;
  String? password;
  String? displayName;
  bool fail = false;

  @override
  Future<AppUser> loginWithEmail({
    required String email,
    required String password,
  }) async {
    this.email = email;
    this.password = password;
    if (fail) throw const WrongPasswordException();
    return const AppUser(uid: 'test');
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    this.email = email;
    if (fail) throw const NetworkRequestFailedException();
  }

  @override
  Future<AppUser> registerWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    this.email = email;
    this.password = password;
    this.displayName = displayName;
    return const AppUser(uid: 'test');
  }
}

void main() {
  testWidgets('registration submits valid details and opens home', (
    tester,
  ) async {
    final auth = _Auth();
    final router = GoRouter(
      initialLocation: '/register',
      routes: [
        GoRoute(
          path: '/register',
          builder: (_, _) => RegisterPage(repository: auth),
        ),
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Text('home')),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.enterText(find.byType(TextField).at(0), ' مجاهد ');
    await tester.enterText(find.byType(TextField).at(1), ' user@example.com ');
    await tester.enterText(find.byType(TextField).at(2), 'password123');
    await tester.enterText(find.byType(TextField).at(3), 'password123');
    await tester.pump();
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.ensureVisible(find.text('إنشاء الحساب'));
    await tester.tap(find.text('إنشاء الحساب'));
    await tester.pumpAndSettle();
    expect(auth.displayName, 'مجاهد');
    expect(auth.email, 'user@example.com');
    expect(find.text('home'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    router.dispose();
  });

  testWidgets('login accepts an existing short password and opens home', (
    tester,
  ) async {
    final auth = _Auth();
    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(
          path: '/login',
          builder: (_, _) => LoginPage(repository: auth),
        ),
        GoRoute(
          path: '/home',
          builder: (_, _) => const Scaffold(body: Text('home')),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.enterText(find.byType(TextField).at(0), ' user@example.com ');
    await tester.enterText(find.byType(TextField).at(1), '123456');
    await tester.pump();
    await tester.ensureVisible(find.text('تسجيل الدخول').first);
    await tester.tap(find.text('تسجيل الدخول').first);
    await tester.pumpAndSettle();
    expect(auth.email, 'user@example.com');
    expect(auth.password, '123456');
    expect(find.text('home'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    router.dispose();
  });

  testWidgets('password reset reports success and network errors', (
    tester,
  ) async {
    final auth = _Auth();
    await tester.pumpWidget(
      MaterialApp(home: ResetPasswordPage(repository: auth)),
    );
    await tester.enterText(find.byType(TextField), ' user@example.com ');
    await tester.ensureVisible(find.text('إرسال الرابط'));
    await tester.tap(find.text('إرسال الرابط'));
    await tester.pumpAndSettle();
    expect(auth.email, 'user@example.com');
    expect(
      find.text('إذا كان البريد مسجلًا، ستصلك رسالة لاستعادة كلمة المرور'),
      findsOneWidget,
    );
    auth.fail = true;
    await tester.tap(find.text('إرسال الرابط'));
    await tester.pumpAndSettle();
    expect(find.text('فشل الاتصال بالشبكة'), findsOneWidget);
  });
}
