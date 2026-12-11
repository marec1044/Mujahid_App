import 'package:flutter/material.dart';

import '../../domain/entities/app_user.dart';

/// The Home greeting: «أهلاً» alone, or «أهلاً، `first name`». Use [textFor]
/// for the exact rendered string.
///
/// The name comes from the account display name. An empty, whitespace-only or
/// missing name falls back to the plain greeting. Only the first name is shown,
/// and a single ellipsized line keeps long names from breaking the header.
class UserGreeting extends StatelessWidget {
  const UserGreeting({super.key, required this.user, this.style});

  final AppUser? user;
  final TextStyle? style;

  static String firstNameOf(String? displayName) {
    final trimmed = displayName?.trim();
    if (trimmed == null || trimmed.isEmpty) return '';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  static String textFor(String? displayName) {
    final firstName = firstNameOf(displayName);
    return firstName.isEmpty ? 'أهلاً' : 'أهلاً، $firstName';
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      textFor(user?.displayName),
      style: style,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.start,
      textDirection: TextDirection.rtl,
    );
  }
}
