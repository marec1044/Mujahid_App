import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Challenge-only redirect helper.
///
/// Redirects are always scheduled after the current frame so no navigation
/// happens during `build()`. Call this from `initState` (or another event
/// handler), never directly from `build`.
void scheduleChallengeRedirect(BuildContext context, String location) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    context.go(location);
  });
}
