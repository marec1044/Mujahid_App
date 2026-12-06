import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';

typedef AuthUserBuilderCallback =
    Widget Function(BuildContext context, AppUser? user);

/// Supplies the signed-in user without blocking the first frame.
///
/// [AuthUserBuilderCallback] receives null until the user is available, so
/// callers can show a neutral fallback while the account loads.
class AuthUserBuilder extends StatefulWidget {
  const AuthUserBuilder({
    super.key,
    required this.repository,
    required this.builder,
  });

  final AuthRepository repository;
  final AuthUserBuilderCallback builder;

  @override
  State<AuthUserBuilder> createState() => _AuthUserBuilderState();
}

class _AuthUserBuilderState extends State<AuthUserBuilder> {
  AppUser? _user;
  StreamSubscription<AppUser?>? _subscription;

  @override
  void initState() {
    super.initState();
    _user = _readCurrentUser();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant AuthUserBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, widget.repository)) {
      _subscription?.cancel();
      _user = _readCurrentUser();
      _subscribe();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  AppUser? _readCurrentUser() {
    try {
      return widget.repository.currentUser;
    } catch (_) {
      // Firebase can still be initializing; the stream below catches up.
      return null;
    }
  }

  void _subscribe() {
    _subscription = widget.repository.authStateChanges().listen(
      (user) {
        if (mounted) setState(() => _user = user);
      },
      onError: (Object _) {
        // Keep the last known user instead of surfacing auth stream errors.
      },
    );
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _user);
}
