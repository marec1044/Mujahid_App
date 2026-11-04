import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_routes.dart';
import 'mujahid_bottom_navigation_bar.dart';

class FeaturePageShell extends StatelessWidget {
  const FeaturePageShell({super.key, required this.currentDestination});

  final MujahidDestination? currentDestination;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: const SizedBox.expand(),
    bottomNavigationBar: MujahidBottomNavigationBar(
      currentDestination: currentDestination,
      onDestinationSelected: (destination) {
        final location = switch (destination) {
          MujahidDestination.home => AppRoutes.home,
          MujahidDestination.settings => AppRoutes.settings,
          MujahidDestination.prayerCompanions => AppRoutes.fajrCompanions,
          MujahidDestination.ai => AppRoutes.aiAssistant,
          MujahidDestination.quran => AppRoutes.quran,
        };
        context.go(location);
      },
    ),
  );
}
