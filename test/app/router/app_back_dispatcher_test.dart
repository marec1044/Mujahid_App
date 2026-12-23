import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_back_dispatcher.dart';

void main() {
  testWidgets('back pops routes, returns root pages home, and confirms exit', (
    tester,
  ) async {
    final messenger = GlobalKey<ScaffoldMessengerState>();
    var exits = 0;
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        for (final path in ['/home', '/page', '/detail'])
          GoRoute(
            path: path,
            builder: (context, state) => Scaffold(body: Text(path)),
          ),
      ],
    );
    final dispatcher = AppBackDispatcher(
      router: router,
      messengerKey: messenger,
      exitApp: () async {
        exits++;
      },
    );
    await tester.pumpWidget(
      MaterialApp.router(
        scaffoldMessengerKey: messenger,
        routeInformationProvider: router.routeInformationProvider,
        routeInformationParser: router.routeInformationParser,
        routerDelegate: router.routerDelegate,
        backButtonDispatcher: dispatcher,
      ),
    );
    router.push('/page');
    await tester.pumpAndSettle();
    router.push('/detail');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('/page'), findsOneWidget);
    router.go('/detail');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/home');
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('اضغط رجوع مرة أخرى للخروج'), findsOneWidget);
    expect(exits, 0);
    await tester.binding.handlePopRoute();
    expect(exits, 1);
    await tester.pumpWidget(const SizedBox());
    router.dispose();
  });
}
