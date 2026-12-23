import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_routes.dart';

/// Pops the active route when possible and uses a safe app destination for
/// screens opened as the first route or from an external notification.
void appBack(BuildContext context, {String fallbackLocation = AppRoutes.home}) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallbackLocation);
  }
}

/// Keep the current page in history when switching destinations, while home
/// starts a clean navigation stack.
void appNavigate(BuildContext context, String location) {
  if (GoRouterState.of(context).uri.path == location) return;
  if (location == AppRoutes.home) {
    context.go(location);
  } else {
    context.push(location);
  }
}
