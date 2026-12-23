import 'package:mujahid/shared/navigation/app_back_navigation.dart';
import 'package:flutter/material.dart';

import '../../app/router/app_routes.dart';
import 'mujahid_bottom_navigation_bar.dart';

class FeaturePageShell extends StatelessWidget {
  const FeaturePageShell({
    super.key,
    required this.currentDestination,
    this.child,
  });

  final MujahidDestination? currentDestination;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: child ?? const SizedBox.expand(),
    bottomNavigationBar: MujahidBottomNavigationBar(
      currentDestination: currentDestination,
      onDestinationSelected: (destination) {
        final location = switch (destination) {
          MujahidDestination.home => AppRoutes.home,
          MujahidDestination.settings => AppRoutes.settings,
          MujahidDestination.prayer => AppRoutes.prayer,
          MujahidDestination.prayerCompanions => AppRoutes.fajrCompanions,
          MujahidDestination.ai => AppRoutes.aiAssistant,
          MujahidDestination.quran => AppRoutes.quran,
        };
        appNavigate(context, location);
      },
    ),
  );
}
