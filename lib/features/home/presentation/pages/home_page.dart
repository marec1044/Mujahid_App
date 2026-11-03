import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mujahid/app/router/app_routes.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mujahid Test')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Hello Mujahid!', style: TextStyle(fontSize: 28)),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => context.go(AppRoutes.login),
              child: const Text('Open Login'),
            ),
          ],
        ),
      ),
    );
  }
}
