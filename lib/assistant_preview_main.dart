import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'app/router/app_routes.dart';
import 'app/theme/light_theme.dart';
import 'features/ai_assistant/presentation/pages/assistant_chat_page.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const AssistantPreviewApp());
}

class AssistantPreviewApp extends StatelessWidget {
  const AssistantPreviewApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Mujahid AI Assistant',
    theme: LightTheme.data,
    locale: const Locale('ar', 'EG'),
    routerConfig: GoRouter(
      initialLocation: AppRoutes.aiAssistant,
      routes: [
        GoRoute(
          path: AppRoutes.aiAssistant,
          builder: (context, state) => const AssistantChatPage(),
        ),
        GoRoute(
          path: AppRoutes.home,
          builder: (context, state) => const Scaffold(
            body: Center(child: Text('Assistant preview is closed.')),
          ),
        ),
      ],
    ),
  );
}
